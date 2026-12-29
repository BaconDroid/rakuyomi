import pytest
import asyncio
from typing import Optional

from pydantic import BaseModel

from . import queries
from .actions import click_button, click_manga, open_search
from .koreader_driver import KOReaderDriver

class UnreadChaptersResponse(BaseModel):
    unread_chapters: Optional[int]

@pytest.mark.llm
async def test_library_view(koreader_driver: KOReaderDriver):
    await koreader_driver.install_source('multi.mangadex')
    await koreader_driver.open_library_view()

    library_view_mangas = await queries.list_mangas(koreader_driver)
    assert len(library_view_mangas) == 0, "Expected no mangas in library view"

    await open_search(koreader_driver, 'houseki no kuni')

    # Click-and-hold on first manga
    mangas = await queries.list_mangas(koreader_driver)
    await click_manga(koreader_driver, mangas[0], hold=2.5)

    await asyncio.sleep(1)

    response = await queries.describe_dialog(koreader_driver)
    assert response.type == 'dialog_visible', "Dialog not visible"

    add_button = next((button for button in response.buttons if 'Add to Library' in button.text), None)
    assert add_button is not None, "Add to Library button not found in dialog"

    koreader_driver.click_element(add_button)
    await koreader_driver.wait_for_event('manga_added_to_library')

    await click_button(koreader_driver, "Back")
    await koreader_driver.wait_for_event('library_view_shown')

    library_view_mangas = await queries.list_mangas(koreader_driver)
    assert len(library_view_mangas) == 1, "Expected one manga in library view"
    assert library_view_mangas[0].name == mangas[0].name, f"Expected manga name '{mangas[0].name}', got '{library_view_mangas[0].name}'"

    # Open chapter listing from library view, then go back
    await click_manga(koreader_driver, library_view_mangas[0])
    await koreader_driver.wait_for_event('chapter_listing_shown')

    await click_button(koreader_driver, "Back")

    await koreader_driver.wait_for_event('library_view_shown')

    # Query how many unread chapters there are for the first manga in the library view,
    # if it is shown.
    response = await koreader_driver.query(
        "How many unread chapters are listed for the first manga in the library view? Return null if there's no information.",
        UnreadChaptersResponse
    )

    assert response.unread_chapters is not None, "Expected unread chapters count to be present"
    assert response.unread_chapters > 0, "Expected unread chapters count to be greater than 0"
