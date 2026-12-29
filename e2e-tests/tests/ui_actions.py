import asyncio
from typing import Any, Callable

from . import ui
from .koreader_driver import KOReaderDriver


async def dump_tree(driver: KOReaderDriver) -> Any:
    return ui.parse(await driver.request_ui_contents())


async def top_window_tree(driver: KOReaderDriver) -> dict[str, Any] | None:
    return ui.top_window(await dump_tree(driver))


async def wait_for_dump(
    driver: KOReaderDriver,
    predicate: Callable[[str], bool],
    description: str,
    timeout: float = 30.0,
) -> str:
    loop = asyncio.get_running_loop()
    deadline = loop.time() + timeout
    while True:
        contents = await driver.request_ui_contents()
        if predicate(contents):
            return contents
        if loop.time() >= deadline:
            raise TimeoutError(f"timed out waiting for {description}")
        await asyncio.sleep(0.25)


async def wait_for_text(driver: KOReaderDriver, text: str, timeout: float = 30.0) -> str:
    return await wait_for_dump(
        driver,
        lambda contents: ui.find_text(ui.parse(contents), text) is not None,
        f"text {text!r}",
        timeout=timeout,
    )


async def wait_for_editable(driver: KOReaderDriver, timeout: float = 15.0) -> dict[str, Any]:
    loop = asyncio.get_running_loop()
    deadline = loop.time() + timeout
    while True:
        top = await top_window_tree(driver)
        node = ui.find_editable(top) if top is not None else None
        if node is not None:
            return node
        if loop.time() >= deadline:
            raise TimeoutError("timed out waiting for a text input")
        await asyncio.sleep(0.25)


async def click_node(driver: KOReaderDriver, node: dict[str, Any], hold: float = 0.0) -> None:
    rect = ui.bounds(node)
    assert rect is not None, node
    driver.click_element(rect, hold=hold)


async def click_text(
    driver: KOReaderDriver,
    text: str,
    exact: bool = False,
    hold: float = 0.0,
    timeout: float = 15.0,
) -> None:
    loop = asyncio.get_running_loop()
    deadline = loop.time() + timeout
    while True:
        top = await top_window_tree(driver)
        node = ui.find_text(top, text, exact=exact) if top is not None else None
        if node is not None:
            await click_node(driver, node, hold=hold)
            return
        if loop.time() >= deadline:
            raise TimeoutError(f"timed out waiting for a widget with text {text!r}")
        await asyncio.sleep(0.25)


async def click_icon(driver: KOReaderDriver, icon: str, timeout: float = 15.0) -> None:
    loop = asyncio.get_running_loop()
    deadline = loop.time() + timeout
    while True:
        top = await top_window_tree(driver)
        node = ui.find_icon(top, icon) if top is not None else None
        if node is not None:
            await click_node(driver, node)
            return
        if loop.time() >= deadline:
            raise TimeoutError(f"timed out waiting for an icon button {icon!r}")
        await asyncio.sleep(0.25)


async def open_search(driver: KOReaderDriver, query: str) -> None:
    await click_icon(driver, "appbar.search")
    editable = await wait_for_editable(driver)
    await click_node(driver, editable)
    await asyncio.sleep(0.3)
    driver.type(query)
    await asyncio.sleep(0.2)
    driver.press_key("enter")
    await driver.wait_for_event("manga_search_results_shown", timeout=60)
