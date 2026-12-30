import asyncio
from typing import Any, Callable

from . import ui
from .koreader_driver import KOReaderDriver

Finder = Callable[[dict[str, Any]], dict[str, Any] | None]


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
        remaining = deadline - loop.time()
        if remaining <= 0:
            raise TimeoutError(f"timed out waiting for {description}")
        try:
            contents = await driver.request_ui_contents(timeout=remaining)
        except TimeoutError:
            raise TimeoutError(f"timed out waiting for {description}") from None
        if predicate(contents):
            return contents
        remaining = deadline - loop.time()
        if remaining <= 0:
            raise TimeoutError(f"timed out waiting for {description}")
        await asyncio.sleep(min(0.25, remaining))


async def wait_for_node(
    driver: KOReaderDriver,
    finder: Finder,
    description: str,
    timeout: float = 15.0,
) -> dict[str, Any]:
    loop = asyncio.get_running_loop()
    deadline = loop.time() + timeout
    while True:
        remaining = deadline - loop.time()
        if remaining <= 0:
            raise TimeoutError(f"timed out waiting for {description}")
        try:
            contents = await driver.request_ui_contents(timeout=remaining)
        except TimeoutError:
            raise TimeoutError(f"timed out waiting for {description}") from None
        top = ui.top_window(ui.parse(contents))
        node = finder(top) if top is not None else None
        if node is not None:
            return node
        remaining = deadline - loop.time()
        if remaining <= 0:
            raise TimeoutError(f"timed out waiting for {description}")
        await asyncio.sleep(min(0.25, remaining))


async def wait_for_text(driver: KOReaderDriver, text: str, timeout: float = 30.0) -> str:
    return await wait_for_dump(
        driver,
        lambda contents: ui.find_text(ui.parse(contents), text) is not None,
        f"text {text!r}",
        timeout=timeout,
    )


async def wait_for_editable(driver: KOReaderDriver, timeout: float = 15.0) -> dict[str, Any]:
    return await wait_for_node(driver, ui.find_editable, "a text input", timeout)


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
    node = await wait_for_node(
        driver,
        lambda top: ui.find_text(top, text, exact=exact),
        f"a widget with text {text!r}",
        timeout,
    )
    await click_node(driver, node, hold=hold)


async def click_icon(driver: KOReaderDriver, icon: str, timeout: float = 15.0) -> None:
    node = await wait_for_node(
        driver,
        lambda top: ui.find_icon(top, icon),
        f"an icon button {icon!r}",
        timeout,
    )
    await click_node(driver, node)


async def tap_outside(driver: KOReaderDriver) -> None:
    driver.click_element(ui.Rect(x=1, y=1, width=2, height=2))


async def fill_editable(driver: KOReaderDriver, text: str, timeout: float = 15.0) -> None:
    editable = await wait_for_editable(driver, timeout=timeout)
    await click_node(driver, editable)
    await asyncio.sleep(0.2)
    driver.type(text)
    await asyncio.sleep(0.1)


async def open_search(driver: KOReaderDriver, query: str) -> None:
    await click_icon(driver, "appbar.search")
    await fill_editable(driver, query)
    driver.press_key("enter")
    await driver.wait_for_event("manga_search_results_shown", timeout=60)
