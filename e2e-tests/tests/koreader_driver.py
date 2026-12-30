import asyncio
from datetime import datetime
import json
import logging
import hashlib
import os
import pyautogui
import pywinctl
import signal
import sys
from collections import namedtuple
from pathlib import Path
from typing import TypeVar, Type
from pydantic import BaseModel, TypeAdapter
from PIL import ImageDraw

from tests.agent import Agent

logger = logging.getLogger(__name__)

T = TypeVar('T', bound=BaseModel)

WindowFrame = namedtuple('WindowFrame', ['left', 'top', 'right', 'bottom'])


def pids_for_home(koreader_home: Path) -> list[int]:
    marker = f"KO_HOME={koreader_home}".encode()
    pids: list[int] = []
    proc = Path('/proc')
    if not proc.is_dir():
        return pids
    for entry in proc.iterdir():
        if not entry.name.isdigit():
            continue
        try:
            environ = (entry / 'environ').read_bytes().split(b'\0')
        except OSError:
            continue
        if marker in environ:
            pids.append(int(entry.name))
    return pids

class KOReaderDriver:
    def __init__(self, agent: Agent | None, koreader_home: Path):
        """Store the optional LLM agent and the per-test KOReader home."""
        self.agent = agent
        self.koreader_home = koreader_home
        self.rakuyomi_home = koreader_home / 'rakuyomi'
        self.rakuyomi_home.mkdir(parents=True, exist_ok=True)
        self.ipc_socket_path = "/tmp/rakuyomi_testing_ipc.sock"
        self.reader = None
        self.writer = None
        self._pending_events: list[dict] = []

    async def __aenter__(self):
        """Context manager enter - starts the KOReader process."""
        # Set up IPC socket
        Path(self.ipc_socket_path).unlink(missing_ok=True)

        # Start server
        server = await asyncio.start_unix_server(
            self._handle_ipc_connection,
            path=self.ipc_socket_path,
            limit=16 * 1024 * 1024,
        )
        self._server = server

        # Write KOReader's settings file
        koreader_settings = """
            return {
                ["color_rendering"] = true,
                ["quickstart_shown_version"] = 202407000289,
            }
        """

        with open(self.koreader_home / "settings.reader.lua", "w") as f:
            f.write(koreader_settings)

        # Write settings file
        settings = {
            "source_lists": [
                "https://aidoku-community.github.io/sources/index.min.json",
            ],
            "languages": ["en"],
            "storage_size_limit": "2GB",
        }

        with open(self.rakuyomi_home / "settings.json", "w") as f:
            json.dump(settings, f, indent=2)

        self.log_lines: list[str] = []
        self.process = await asyncio.create_subprocess_exec(
            'dev',
            stdout=asyncio.subprocess.PIPE,
            stderr=asyncio.subprocess.PIPE,
            env={
                **os.environ,
                'RAKUYOMI_IS_TESTING': '1',
                'KO_HOME': self.koreader_home,
            },
            process_group=0
        )
        self._log_tasks = [
            asyncio.create_task(self._drain_log(self.process.stdout)),
            asyncio.create_task(self._drain_log(self.process.stderr)),
        ]

        # Wait for KOReader to connect via IPC
        try:
            initialization_timeout = float(os.environ.get('RAKUYOMI_TEST_INITIALIZATION_TIMEOUT', '30'))

            async with asyncio.timeout(initialization_timeout):
                while not self.reader:
                    await asyncio.sleep(0.1)
                logger.info('KOReader connected to IPC socket')

                await self.wait_for_event('initialized', initialization_timeout)
        except TimeoutError:
            await self._stop_process()
            raise TimeoutError("Timeout waiting for IPC connection/initialization")

        # For some reason, sometimes KOReader decides to disable input handling on initialization.
        # Wait for a bit after initialization for hooks to work.
        await asyncio.sleep(1)
        logger.info('Waited for KOReader\'s user input handling to be enabled')

        window = next(
            (w for w in pywinctl.getAllWindows() if w.title.endswith('KOReader')),
            None
        )

        if not window:
            await self._stop_process()
            raise RuntimeError("KOReader window not found, is it running?")

        self.window = window
        self.window.moveTo(0, 0, wait=True)

        return self

    async def __aexit__(self, exc_type, exc_val, exc_tb):
        """Context manager exit - cleans up the KOReader process."""
        if self.writer:
            self.writer.close()
            await self.writer.wait_closed()

        if hasattr(self, '_server'):
            self._server.close()
            await self._server.wait_closed()

        Path(self.ipc_socket_path).unlink(missing_ok=True)

        await self._stop_process()

    async def _drain_log(self, stream):
        while True:
            line = await stream.readline()
            if not line:
                break
            text = line.decode(errors='replace').rstrip('\n')
            self.log_lines.append(text)
            sys.stderr.write(text + '\n')
            sys.stderr.flush()

    def lua_errors(self) -> list[str]:
        errors: list[str] = []
        seen: set[int] = set()
        for index, line in enumerate(self.log_lines):
            if (
                'error in wrapped function' in line
                or 'Error handling command' in line
                or 'stack traceback:' in line
            ):
                end = min(len(self.log_lines), index + 12)
                for context_index in range(max(0, index - 1), end):
                    if context_index not in seen:
                        seen.add(context_index)
                        errors.append(self.log_lines[context_index])
        return errors

    def assert_no_lua_errors(self) -> None:
        errors = self.lua_errors()
        assert not errors, 'Lua errors logged:\n' + '\n'.join(errors[-40:])

    async def _stop_process(self):
        if hasattr(self, 'process') and self.process:
            try:
                os.killpg(os.getpgid(self.process.pid), signal.SIGTERM)
            except ProcessLookupError:
                pass
        for pid in pids_for_home(self.koreader_home):
            try:
                os.kill(pid, signal.SIGKILL)
            except ProcessLookupError:
                pass
        if hasattr(self, 'process') and self.process:
            try:
                await asyncio.wait_for(self.process.wait(), 5)
            except TimeoutError:
                logger.warning('Timed out waiting for KOReader process to exit')
        for task in getattr(self, '_log_tasks', []):
            task.cancel()

    async def _handle_ipc_connection(self, reader: asyncio.StreamReader, writer: asyncio.StreamWriter):
        """Handles new IPC connections."""
        self.reader = reader
        self.writer = writer

    async def _send_ipc_command(self, command_type: str, params: dict | None = None):
        """Sends a command to KOReader via IPC."""
        if not self.writer:
            raise RuntimeError("No IPC connection available")

        message = {
            "type": command_type,
            "params": params or {}
        }
        self.writer.write(json.dumps(message).encode() + b'\n')
        await self.writer.drain()

    def activate_window(self):
        """Activates the KOReader window."""
        self.window.activate(wait=True)

    async def open_library_view(self):
        """Opens the library view in KOReader."""
        self.activate_window()
        pyautogui.hotkey('shift', 'f9')

        await self.wait_for_event('library_view_shown')

    async def request_ui_contents(self, timeout: float = 15) -> str:
        """Requests and returns the current UI contents."""
        start = datetime.now()
        self._pending_events = [
            event for event in self._pending_events if event.get('type') != 'ui_contents'
        ]
        await self._send_ipc_command("dump_ui")

        event = await self.wait_for_event('ui_contents', timeout=timeout)
        ui_contents: str = event['params']['contents']
        duration = datetime.now() - start

        logger.info(f'Requested UI contents in {duration.total_seconds()}s, hash is {hashlib.sha256(ui_contents.encode()).hexdigest()}')

        return ui_contents

    async def open_reader_config(self, timeout: float = 15) -> None:
        """
        Opens the reader config menu and waits for the hook acknowledgement.
        """
        await self._send_ipc_command("open_reader_config")
        event = await self.wait_for_event("reader_config_shown", timeout=timeout)
        assert event["params"]["ok"], "reader config hook could not open the reader menu"

    async def install_source(self, source_id: str) -> None:
        """
        Installs a source in KOReader.

        Args:
            source_id: The ID of the source to install
        """
        await self._send_ipc_command("install_source", {"source_id": source_id})
        await self.wait_for_event('source_installed')

    async def screenshot(self, output: Path) -> None:
        """
        Takes a screenshot of the KOReader window and saves it to the specified output path.

        Args:
            output: Path to save the screenshot
        """
        self.activate_window()

        cursor_position = pyautogui.position()
        img = pyautogui.screenshot(None)
        draw = ImageDraw.Draw(img)
        radius = 10
        draw.ellipse([
            cursor_position.x - radius,
            cursor_position.y - radius,
            cursor_position.x + radius,
            cursor_position.y + radius
        ], fill='red')
        img.save(output)

    async def query(self, query: str, response_class: Type[T] | TypeAdapter[T], timeout=15) -> T:
        """
        Performs a query on the current UI contents and returns the response.

        Args:
            query: The query string to send to the agent
            response_class: The Pydantic model class to parse the response into
            timeout: How long to wait for the UI contents

        Returns:
            An instance of response_class containing the query results
        """
        ui_contents = await self.request_ui_contents(timeout=timeout)

        if self.agent is None:
            self.agent = Agent()

        return self.agent.query(
            ui_contents=ui_contents,
            query=query,
            response_class=response_class
        )

    def type(self, text: str):
        """
        Types the given text into the active window.

        Args:
            text: The text to type
        """
        self.activate_window()

        pyautogui.write(text)

    def press_key(self, key: str):
        self.activate_window()
        pyautogui.press(key)

    def hotkey(self, *keys: str):
        self.activate_window()
        pyautogui.hotkey(*keys)

    def click_element(self, element_location, hold: float = 0.0):
        """
        Clicks on an element based on its location response.

        Args:
            element_location: A LocateButtonResponse or similar object containing x, y, width, height
            hold: How long to hold the mouse button down
        """
        self.activate_window()
        window_offset_x = element_location.x + element_location.width // 2
        window_offset_y = element_location.y + element_location.height // 2

        window_area = self._get_window_frame()
        x = window_area.left + window_offset_x
        y = window_area.top + window_offset_y

        logger.info(f'Clicking on {window_offset_x}x{window_offset_y} inside the window -> {x}x{y} real position (window frame: {window_area})')

        pyautogui.moveTo(x=x, y=y)
        pyautogui.mouseDown()
        pyautogui.sleep(hold if hold > 0 else 0.1)
        pyautogui.mouseUp()

    async def wait_for_event(self, event_type: str, timeout: float = 15.0) -> dict:
        """
        Waits for a specific event from stdout with timeout.

        Args:
            event_type: The type of event to wait for
            timeout: Maximum time to wait in seconds

        Returns:
            The event message as a dictionary

        Raises:
            TimeoutError: If event is not received within timeout
        """

        if not self.reader:
            raise RuntimeError("No IPC connection available")
        for index, message in enumerate(self._pending_events):
            if message.get('type') == event_type:
                return self._pending_events.pop(index)

        try:
            async with asyncio.timeout(timeout):
                while True:
                    line = await self.reader.readline()

                    try:
                        json_message = json.loads(line)
                    except:
                        logger.debug(f'Couldn\'t parse line: "{line}"')
                        continue
                    if json_message.get('type') == event_type:
                        return json_message
                    self._pending_events.append(json_message)
        except TimeoutError:
            raise TimeoutError(f"Timeout waiting for event: {event_type}")

    def _get_window_frame(self) -> WindowFrame:
        if 'CI' in os.environ:
            # pywinctl fucks up when we're running under openbox.
            # For now, hardcode the window dimensions when under CI.
            return WindowFrame(
                left=1,
                top=23,
                right=1 + 800,
                bottom=23 + 600,
            )

        left = self.window.left
        top = self.window.top
        return WindowFrame(
            left=left,
            top=top,
            right=left + self.window.width,
            bottom=top + self.window.height,
        )
