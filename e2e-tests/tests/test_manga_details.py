import pytest
import asyncio

from . import queries
from .actions import click_manga, open_search
from .koreader_driver import KOReaderDriver


@pytest.mark.llm
async def test_manga_details(koreader_driver: KOReaderDriver):
    await koreader_driver.install_source('multi.mangadex')
    await koreader_driver.open_library_view()
    await open_search(koreader_driver, 'houseki no kuni')

    mangas = await queries.list_mangas(koreader_driver)
    assert mangas, 'Expected search results for Houseki no Kuni'

    await click_manga(koreader_driver, mangas[0], hold=2.5)
    await asyncio.sleep(1)

    response = await queries.describe_dialog(koreader_driver)
    assert response.type == 'dialog_visible', response
    details = next((button for button in response.buttons if 'Details' in button.text), None)
    assert details is not None, response
    koreader_driver.click_element(details)

    contents = ''
    for _ in range(25):
        await asyncio.sleep(1)
        contents = await koreader_driver.request_ui_contents()
        if 'Source:' in contents:
            break

    assert 'Source: MangaDex' in contents
    assert 'Languages:' in contents
    assert 'English' in contents
    assert 'Repository:' not in contents
