# End-to-end tests

Drives a real KOReader instance with the rakuyomi plugin loaded, through the
KOReader IPC socket, and asserts on what the UI shows. These tests start the
Rust server, open views, and take screenshots, so they are slow and need a
display.

## Requirements

- **Python 3.13.** This is the version the tests are run with. `pyproject.toml`
  allows 3.11 and newer, the lockfile pins `pydantic-core` 2.50.5, and
  `devenv.nix` provides `python313Full`.
- **KOReader plus the plugin**, provided by the `dev` script, which runs
  `nix run .#rakuyomi.koreader-with-plugin`. The driver launches `dev` and
  waits for the IPC socket, so `nix` and the devenv shell (for `dev` and
  `poetry`) need to be available.
- **An X display.** `xvfb-run` works headless; in practice a manual Xvfb
  wrapper with openbox was more reliable (ensure `~/.Xauthority` exists for
  pyautogui, an empty file is enough).

## Running

Run the poetry commands from `e2e-tests/`:

```sh
cd e2e-tests
poetry install --no-root
xvfb-run -a poetry run pytest
```

Manual headless setup when `xvfb-run` has auth issues:

```sh
Xvfb :99 -screen 0 1280x1024x24 -nolisten tcp &
DISPLAY=:99 openbox &
touch ~/.Xauthority
DISPLAY=:99 poetry run pytest -s
```

`devenv.nix` wires the same thing up as `test-e2e`.

## Deterministic tests

`tests/test_ui_flows.py` and `tests/test_ui_screens.py` drive the same KOReader
instance without an LLM: they parse the UI dump (`tests/ui.py`), click widgets
by their text or icon (`tests/ui_actions.py`), and wait on the plugin's
testing events. `test_ui_flows.py` covers the core search/library/reading flows,
while `test_ui_screens.py` covers the library menu screens and the larger
deterministic flows: source management, playlists, settings, task manager,
search/chapter menus, chapter actions, offline/error recovery and the reader
chapter popup. They run by default, with no API keys needed:

```sh
poetry run pytest
```

They still need a network connection for source installs and searches. The
former LLM-driven flows are now covered deterministically. The optional LLM
harness remains available for checks that genuinely need semantic judgment:
mark such tests `llm`; they read `OPENAI_API_KEY`, `OPENAI_BASE_URL` and
`OPENAI_MODEL` and run with `poetry run pytest -m llm`.
`RAKUYOMI_TEST_INITIALIZATION_TIMEOUT` raises the startup budget, because the
first run builds the server from source. To avoid rebuilding inside the first
test, set `RAKUYOMI_SERVER_COMMAND_OVERRIDE` and
`RAKUYOMI_CBZ_METADATA_READER_COMMAND_OVERRIDE` to prebuilt debug binaries.
Failure screenshots are written to the ignored `screenshots/` directory; LLM
queries also save their UI dumps there.
