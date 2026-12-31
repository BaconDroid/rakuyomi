import asyncio
from pathlib import Path
from typing import AsyncGenerator
import pytest
from pytest import FixtureRequest

from .koreader_driver import KOReaderDriver
from .phase_report_hook import phase_report_key

@pytest.fixture
async def koreader_driver(request: FixtureRequest, tmp_path: Path) -> AsyncGenerator[KOReaderDriver]:
    async with KOReaderDriver(None, tmp_path) as driver:
        yield driver

        # Screenshot the KOReader window on failure
        test_call = request.node.stash[phase_report_key].get('call')

        await asyncio.sleep(0.1)
        lua_errors = driver.lua_errors()
        if lua_errors:
            request.node.add_report_section('teardown', 'lua errors', '\n'.join(lua_errors))
        if test_call is not None and test_call.passed:
            driver.assert_no_lua_errors()

        if test_call is not None and test_call.failed:
            screenshot_folder = Path('screenshots')
            screenshot_folder.mkdir(parents=True, exist_ok=True)

            screenshot_path = screenshot_folder / f'{request.node.name}.png'
            await driver.screenshot(screenshot_path)

            request.node.add_report_section('teardown', 'screenshot', f'![Screenshot]({screenshot_path})')
