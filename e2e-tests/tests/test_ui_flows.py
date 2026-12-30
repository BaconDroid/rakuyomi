from typing import Any

from . import ui
from .koreader_driver import KOReaderDriver
from .ui_actions import (
    click_icon,
    click_node,
    click_text,
    open_search,
    top_window_tree,
    wait_for_dump,
    wait_for_text,
)


async def items_on_top(driver: KOReaderDriver) -> list[dict[str, Any]]:
    top = await top_window_tree(driver)
    assert top is not None, "no visible window"
    return ui.list_items(top)


def items_per_row(items: list[dict[str, Any]]) -> list[int]:
    rows: dict[int, int] = {}
    for item in items:
        rect = ui.bounds(item)
        assert rect is not None
        rows[rect.y] = rows.get(rect.y, 0) + 1
    return list(rows.values())


async def test_continue_reading_flow(koreader_driver: KOReaderDriver):
    await koreader_driver.install_source("en.mangapill")
    await koreader_driver.open_library_view()
    contents = await wait_for_text(koreader_driver, "No mangas found in library", timeout=30)
    assert "No mangas found in library" in contents
    await open_search(koreader_driver, "houseki no kuni")

    results = await items_on_top(koreader_driver)
    assert results, "expected search results"
    manga_title = results[0]["text"]

    await click_node(koreader_driver, results[0], hold=2.5)
    await click_text(koreader_driver, "Add to Library")
    await koreader_driver.wait_for_event("manga_added_to_library", timeout=60)

    await click_icon(koreader_driver, "close")
    await koreader_driver.wait_for_event("library_view_shown", timeout=30)

    library_items = await items_on_top(koreader_driver)
    item = next((it for it in library_items if it.get("text") == manga_title), None)
    assert item is not None, f"{manga_title!r} not in library listing"

    await click_node(koreader_driver, item)
    await koreader_driver.wait_for_event("chapter_listing_shown", timeout=60)
    chapters = await items_on_top(koreader_driver)
    assert chapters, "expected chapters in listing"
    await click_icon(koreader_driver, "close")
    await koreader_driver.wait_for_event("library_view_shown", timeout=30)

    library_items = await items_on_top(koreader_driver)
    item = next(it for it in library_items if it.get("text") == manga_title)
    status_text = (item.get("mandatory") or "") + " " + (item.get("post_text") or "")
    assert "\uf0f3" in status_text, f"expected unread count in {status_text!r}"
    assert any(ch.isdigit() for ch in status_text.split("\uf0f3", 1)[1]), status_text
    await click_node(koreader_driver, item, hold=2.5)
    await click_text(koreader_driver, "Continue Reading")

    await wait_for_text(koreader_driver, "Resume reading with:", timeout=30)
    await click_text(koreader_driver, "Read", exact=True)
    await koreader_driver.wait_for_event("manga_reader_shown", timeout=180)
    await wait_for_dump(koreader_driver, lambda contents: ".cbz" in contents, "reader document", timeout=30)


async def test_search_view_modes_toggle(koreader_driver: KOReaderDriver):
    await koreader_driver.install_source("multi.mangadex")
    await koreader_driver.open_library_view()
    await open_search(koreader_driver, "houseki no kuni")

    base_items = await items_on_top(koreader_driver)
    assert len(base_items) > 1
    assert all(not item.get("manga_cover") for item in base_items)

    await click_icon(koreader_driver, "column.two")
    event = await koreader_driver.wait_for_event("search_view_mode_changed", timeout=15)
    assert event["params"]["mode"] == "cover"
    cover_items = await items_on_top(koreader_driver)
    assert len(cover_items) > 1
    assert all(item.get("manga_cover") for item in cover_items)

    await click_icon(koreader_driver, "column.two")
    event = await koreader_driver.wait_for_event("search_view_mode_changed", timeout=15)
    assert event["params"]["mode"] == "grid"
    grid_items = await items_on_top(koreader_driver)
    assert len(grid_items) > 1
    assert all(item.get("manga_cover") for item in grid_items)
    assert max(items_per_row(grid_items)) > 1

    await click_icon(koreader_driver, "close")
    await koreader_driver.wait_for_event("library_view_shown", timeout=30)
    await open_search(koreader_driver, "houseki no kuni")
    reopened_items = await items_on_top(koreader_driver)
    assert len(reopened_items) > 1
    assert all(item.get("manga_cover") for item in reopened_items)
    assert max(items_per_row(reopened_items)) > 1


async def test_manga_details_from_search(koreader_driver: KOReaderDriver):
    await koreader_driver.install_source("multi.mangadex")
    await koreader_driver.open_library_view()
    await open_search(koreader_driver, "houseki no kuni")

    results = await items_on_top(koreader_driver)
    assert results, "expected search results"
    await click_node(koreader_driver, results[0], hold=2.5)
    await click_text(koreader_driver, "Details")

    contents = await wait_for_text(koreader_driver, "Source: ", timeout=60)
    assert "Source: MangaDex" in contents
    assert "Languages:" in contents
    assert "English" in contents
    assert "Repository:" not in contents
