import pytest
from typing import Literal

from pydantic import BaseModel

from .actions import click_button, open_search, toggle_search_view_mode
from .koreader_driver import KOReaderDriver


class SearchViewModeResponse(BaseModel):
    mode: Literal['base', 'cover', 'grid']


async def get_search_view_mode(driver: KOReaderDriver) -> str:
    response = await driver.query(
        "What is the current view mode of the search results? "
        "Reply with 'base' if items are shown as a plain text list with no images, "
        "'cover' if items show cover art on the left side next to text, "
        "or 'grid' if items are arranged in multiple columns each showing cover art.",
        SearchViewModeResponse,
    )
    return response.mode


@pytest.mark.llm
async def test_search_view_modes(koreader_driver: KOReaderDriver):
    await koreader_driver.install_source('multi.mangadex')
    await koreader_driver.open_library_view()

    # Open an initial search
    await open_search(koreader_driver, 'houseki no kuni')

    # Default should be base (list) view
    mode = await get_search_view_mode(koreader_driver)
    assert mode == 'base', f"Expected default view mode 'base', got '{mode}'"

    # Tap toggle → cover
    await toggle_search_view_mode(koreader_driver)

    mode = await get_search_view_mode(koreader_driver)
    assert mode == 'cover', f"Expected view mode 'cover', got '{mode}'"

    # Tap toggle → grid
    await toggle_search_view_mode(koreader_driver)

    mode = await get_search_view_mode(koreader_driver)
    assert mode == 'grid', f"Expected view mode 'grid', got '{mode}'"

    # Close search and reopen — mode should persist
    await click_button(koreader_driver, "Back")

    await open_search(koreader_driver, 'houseki no kuni')

    mode = await get_search_view_mode(koreader_driver)
    assert mode == 'grid', f"Expected persisted view mode 'grid', got '{mode}'"
