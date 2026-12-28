import asyncio
from typing import Optional, Literal, Annotated
from pydantic import BaseModel, TypeAdapter, Field

from . import queries
from .actions import click_button, click_manga, go_to_listing_page, open_library_menu, open_search
from .queries.locate_button import LocateButtonResponse
from .koreader_driver import KOReaderDriver

class Chapter(BaseModel):
    volume_number: Optional[int]
    chapter_number: Optional[int]
    title: str
    scanlator: str

class ChapterQueryResponse(BaseModel):
    chapters: list[Chapter]

class ReaderVisibleResponse(BaseModel):
    type: Literal['reader_visible']
    current_file: str

class ReaderNotVisibleResponse(BaseModel):
    type: Literal['reader_not_visible']

ReaderResponse: TypeAdapter[Annotated[ReaderVisibleResponse | ReaderNotVisibleResponse, Field(discriminator='type')]] = TypeAdapter(Annotated[ReaderVisibleResponse | ReaderNotVisibleResponse, Field(discriminator='type')])

async def test_open_chapter(koreader_driver: KOReaderDriver):
    # Open library view
    await koreader_driver.open_library_view()

    # Click on the menu button
    await open_library_menu(koreader_driver)

    # Click on the "Manage sources" button
    await click_button(koreader_driver, "Manage sources")
    await koreader_driver.wait_for_event('installed_sources_listing_shown')

    # Click on the add button
    add_button = await koreader_driver.query("Locate the 'plus' button, in the top left corner", LocateButtonResponse)
    koreader_driver.click_element(add_button)
    await koreader_driver.wait_for_event('available_sources_listing_shown')

    await go_to_listing_page(koreader_driver, 8)

    # Get list of sources
    available_sources = await queries.list_available_sources(koreader_driver)
    mangapill_source = next(
        (source for source in available_sources if source.name == 'MangaPill'),
        None
    )
    assert mangapill_source is not None, "Couldn't find the MangaPill source"

    install_source = await koreader_driver.query(
        f"Find the menu item with the text '{mangapill_source.name} (version {mangapill_source.version})'",
        LocateButtonResponse
    )
    koreader_driver.click_element(install_source)
    await koreader_driver.wait_for_event('source_installed')

    # Go back to the Library View
    await koreader_driver.open_library_view()

    await open_search(koreader_driver, 'houseki no kuni')

    # Click on first manga
    mangas = await queries.list_mangas(koreader_driver)
    await click_manga(koreader_driver, mangas[0])
    await koreader_driver.wait_for_event('chapter_listing_shown')

    # Get chapters and click first one
    chapter_response = await koreader_driver.query(
        "What chapters are listed in the current page?",
        ChapterQueryResponse
    )
    assert len(chapter_response.chapters) > 0, "No chapters found for manga"
    
    # Click on first chapter
    location = await koreader_driver.query(
        f"Find the menu item for chapter {chapter_response.chapters[0].chapter_number} "
        "and return its bounding box: x and y are the item's top-left corner, plus width and height.",
        LocateButtonResponse
    )
    koreader_driver.click_element(location)
    await koreader_driver.wait_for_event('manga_reader_shown', timeout=60)

    # After the reader is shown, KOReader inhibits input handling for a while.
    # Wait until input handling is restored.
    await asyncio.sleep(10)
    
    # Verify we're in reader view
    response = await koreader_driver.query(
        "Is the reader visible? If so, what is the current file being displayed?",
        ReaderResponse,
        timeout=45
    )

    assert response.type == 'reader_visible'
    assert response.current_file is not None
