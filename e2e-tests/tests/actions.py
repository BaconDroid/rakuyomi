import asyncio

from . import queries
from .koreader_driver import KOReaderDriver
from .queries.list_mangas import Manga
from .queries.locate_button import LocateButtonResponse


async def open_library_menu(driver: KOReaderDriver) -> None:
    menu_button = await driver.query(
        "Find the appbar.settings icon button in the top-left corner of the Library title bar "
        "(the leftmost 46x46 icon button; do not pick the filter or notification glyph buttons). "
        "Return its bounding box.",
        LocateButtonResponse,
    )
    driver.click_element(menu_button)
    await driver.wait_for_event('library_view_menu_opened')


async def open_search(driver: KOReaderDriver, query: str) -> None:
    search_button = await driver.query(
        "Find the appbar.search icon button in the Library title bar "
        "(the magnifying glass icon to the right of the settings icon). Return its bounding box.",
        LocateButtonResponse,
    )
    driver.click_element(search_button)
    await asyncio.sleep(0.5)

    input_field = await driver.query(
        "Find the editable text input field in the Manga search dialog. Return its bounding box.",
        LocateButtonResponse,
    )
    driver.click_element(input_field)
    await asyncio.sleep(0.2)
    driver.type(query)
    await asyncio.sleep(0.2)
    driver.press_key('enter')
    await driver.wait_for_event('manga_search_results_shown')


async def go_to_listing_page(driver: KOReaderDriver, page: int) -> None:
    page_button = await driver.query(
        "Find the page indicator button in the bottom bar showing 'Page X of Y' and return its bounding box.",
        LocateButtonResponse,
    )
    for _ in range(3):
        driver.click_element(page_button)
        await asyncio.sleep(0.4)
        contents = await driver.request_ui_contents()
        if 'keyboard =' in contents:
            break
    input_field = await driver.query(
        "Find the editable text input field in the Enter page number dialog. Return its bounding box.",
        LocateButtonResponse,
    )
    driver.click_element(input_field)
    await asyncio.sleep(0.2)
    driver.type(str(page))
    await asyncio.sleep(0.2)
    driver.press_key('enter')
    await asyncio.sleep(0.5)


async def click_button(driver: KOReaderDriver, label: str) -> None:
    button = await queries.locate_button(driver, label)
    driver.click_element(button)


async def click_manga(driver: KOReaderDriver, manga: Manga, hold: float = 0.0) -> None:
    location = await driver.query(
        f"Find the menu item with the text '{manga.name} ({manga.source})'",
        LocateButtonResponse
    )
    driver.click_element(location, hold=hold)


async def toggle_search_view_mode(driver: KOReaderDriver) -> None:
    toggle = await driver.query(
        "Locate the view mode toggle icon button in the top left corner of the title bar",
        LocateButtonResponse,
    )
    driver.click_element(toggle)
    await driver.wait_for_event('search_view_mode_changed')
