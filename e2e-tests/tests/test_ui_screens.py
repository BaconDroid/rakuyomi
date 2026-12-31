import asyncio
import os
import re
import signal
from pathlib import Path
from typing import Any

from . import ui
from .koreader_driver import KOReaderDriver, pids_for_home
from .ui_actions import (
    click_icon,
    click_node,
    add_first_search_result_to_library,
    click_text,
    fill_editable,
    items_on_top,
    open_chapter_listing,
    open_search,
    tap_outside,
    top_window_tree,
    wait_for_dump,
    wait_for_text,
)


async def open_library_menu(driver: KOReaderDriver) -> None:
    await click_icon(driver, "appbar.settings")
    await driver.wait_for_event("library_view_menu_opened", timeout=15)


async def open_from_library_menu(driver: KOReaderDriver, label: str) -> None:
    await open_library_menu(driver)
    await click_text(driver, label)


async def back_to_library(driver: KOReaderDriver) -> None:
    await click_icon(driver, "chevron.left")
    await driver.wait_for_event("library_view_shown", timeout=30)


async def test_library_menu_entries(koreader_driver: KOReaderDriver):
    await koreader_driver.open_library_view()

    await open_library_menu(koreader_driver)
    contents = await wait_for_text(koreader_driver, "Search for mangas", timeout=15)
    for label in (
        "Search for mangas",
        "Search favorites",
        "Cleaner chapters",
        "Playlists",
        "Refresh mangas",
        "Refresh details",
        "Manage sources",
        "Source lists",
        "Languages",
        "Settings",
        "Tracking",
        "Sync Database",
        "Cookie Sync",
        "Sync Cookies",
        "System resources",
        "Task manager",
        "Check for updates",
    ):
        assert label in contents, f"missing library menu entry {label!r}"
    await tap_outside(koreader_driver)
    await wait_for_dump(
        koreader_driver,
        lambda c: "Search for mangas" not in c,
        "library menu to close",
        timeout=15,
    )


async def test_library_menu_dialogs(koreader_driver: KOReaderDriver):
    await koreader_driver.open_library_view()

    await open_from_library_menu(koreader_driver, "Search favorites")
    await wait_for_text(koreader_driver, "Favorite search...", timeout=15)
    await click_text(koreader_driver, "Cancel", exact=True)
    await wait_for_dump(koreader_driver, lambda c: "Favorite search..." not in c, "favorite search to close", timeout=15)

    await open_from_library_menu(koreader_driver, "Cleaner chapters")
    contents = await wait_for_text(koreader_driver, "IMPORTANT", timeout=15)
    assert "Normal" in contents and "Chapter read done" in contents
    await tap_outside(koreader_driver)
    await wait_for_dump(koreader_driver, lambda c: "IMPORTANT" not in c, "cleaner dialog to close", timeout=15)

    await open_from_library_menu(koreader_driver, "Playlists")
    await wait_for_text(koreader_driver, "No playlists yet.", timeout=15)
    await click_text(koreader_driver, "New Playlist")
    await wait_for_text(koreader_driver, "Playlist name", timeout=15)
    await click_text(koreader_driver, "Cancel", exact=True)
    await wait_for_dump(koreader_driver, lambda c: "Playlist name" not in c, "new playlist dialog to close", timeout=15)
    await tap_outside(koreader_driver)
    await wait_for_dump(koreader_driver, lambda c: "No playlists yet." not in c, "playlist dialog to close", timeout=15)


async def test_source_lists_and_languages_add_remove(koreader_driver: KOReaderDriver):
    await koreader_driver.open_library_view()

    source_list_url = "https://example.com/index.json"
    await open_from_library_menu(koreader_driver, "Source lists")
    await koreader_driver.wait_for_event("source_lists_listing_shown", timeout=30)
    await click_icon(koreader_driver, "plus")
    await wait_for_text(koreader_driver, "Add source list", timeout=15)
    await fill_editable(koreader_driver, source_list_url)
    koreader_driver.press_key("enter")
    await wait_for_text(koreader_driver, "Aidoku", timeout=15)
    await click_text(koreader_driver, "Aidoku", exact=True)
    await wait_for_text(koreader_driver, source_list_url, timeout=15)
    await click_text(koreader_driver, source_list_url, exact=True)
    await click_text(koreader_driver, "Remove", exact=True)
    await wait_for_dump(
        koreader_driver,
        lambda c: source_list_url not in c,
        "source list to be removed",
        timeout=15,
    )
    await click_icon(koreader_driver, "close")
    await koreader_driver.wait_for_event("library_view_shown", timeout=30)

    await open_from_library_menu(koreader_driver, "Languages")
    await koreader_driver.wait_for_event("languages_listing_shown", timeout=30)
    await click_icon(koreader_driver, "plus")
    await wait_for_text(koreader_driver, "Add language", timeout=15)
    await fill_editable(koreader_driver, "fr")
    koreader_driver.press_key("enter")
    await wait_for_text(koreader_driver, "French", timeout=15)
    await click_text(koreader_driver, "French", exact=True)
    await click_text(koreader_driver, "Remove", exact=True)
    await wait_for_dump(koreader_driver, lambda c: "French" not in c, "added language to be removed", timeout=15)
    await click_icon(koreader_driver, "close")
    await koreader_driver.wait_for_event("library_view_shown", timeout=30)


async def test_library_titlebar_controls(koreader_driver: KOReaderDriver):
    await koreader_driver.open_library_view()

    await click_text(koreader_driver, "\uf0b0")
    await wait_for_text(koreader_driver, "Filter by reading status", timeout=15)
    await tap_outside(koreader_driver)
    await wait_for_dump(
        koreader_driver,
        lambda c: "Filter by reading status" not in c,
        "status filter dialog to close",
        timeout=15,
    )

    await click_text(koreader_driver, "\uf0f3")
    contents = await wait_for_text(koreader_driver, "Notification", timeout=30)
    assert "No notification" in contents
    await click_icon(koreader_driver, "appbar.pokeball")
    await wait_for_text(koreader_driver, "Cleared all notifications!", timeout=15)
    await tap_outside(koreader_driver)
    await wait_for_dump(
        koreader_driver,
        lambda c: "Cleared all notifications!" not in c,
        "clear notifications message to close",
        timeout=15,
    )
    await click_icon(koreader_driver, "close")
    await koreader_driver.wait_for_event("library_view_shown", timeout=30)

    await click_icon(koreader_driver, "align.center")
    await wait_for_text(koreader_driver, "Library sorting mode", timeout=15)
    await click_text(koreader_driver, "Close", exact=True)
    await wait_for_dump(
        koreader_driver,
        lambda c: "Library sorting mode" not in c,
        "sorting dialog to close",
        timeout=15,
    )

    await click_icon(koreader_driver, "column.two")
    await wait_for_text(koreader_driver, "No playlists yet.", timeout=15)
    await tap_outside(koreader_driver)
    await wait_for_dump(
        koreader_driver,
        lambda c: "No playlists yet." not in c,
        "playlist dialog to close",
        timeout=15,
    )


async def test_library_search_favorites_and_mangas(koreader_driver: KOReaderDriver):
    manga_title = await add_first_search_result_to_library(
        koreader_driver, "en.mangapill", "houseki no kuni"
    )

    await open_from_library_menu(koreader_driver, "Search favorites")
    await wait_for_text(koreader_driver, "Favorite search...", timeout=15)
    await fill_editable(koreader_driver, "houseki")
    koreader_driver.press_key("enter")
    await wait_for_text(koreader_driver, manga_title, timeout=15)

    await open_from_library_menu(koreader_driver, "Search for mangas")
    await wait_for_text(koreader_driver, "Manga search...", timeout=15)
    await fill_editable(koreader_driver, "houseki no kuni")
    koreader_driver.press_key("enter")
    await koreader_driver.wait_for_event("manga_search_results_shown", timeout=60)
    results = await items_on_top(koreader_driver)
    assert results, "expected search results from library menu search"
    await click_icon(koreader_driver, "close")
    await koreader_driver.wait_for_event("library_view_shown", timeout=30)


async def test_library_refresh_and_update_check(koreader_driver: KOReaderDriver):
    await add_first_search_result_to_library(koreader_driver, "en.mangapill", "houseki no kuni")

    for action, success in (
        ("Refresh details", "All manga details refresh!"),
        ("Refresh mangas", "All chapters manga updated!"),
    ):
        await open_from_library_menu(koreader_driver, action)
        contents = await wait_for_dump(
            koreader_driver,
            lambda c: success in c,
            f"{action} success result",
            timeout=120,
        )
        assert success in contents
        await tap_outside(koreader_driver)
        await wait_for_dump(
            koreader_driver,
            lambda c: success not in c,
            f"{action} message to close",
            timeout=15,
        )

    await open_from_library_menu(koreader_driver, "Check for updates")
    contents = await wait_for_text(koreader_driver, "Could not get build info", timeout=60)
    assert "Could not get build info" in contents
    await tap_outside(koreader_driver)


async def test_offline_message_paths(koreader_driver: KOReaderDriver):
    await koreader_driver.open_library_view()
    await koreader_driver._send_ipc_command("set_offline")
    await asyncio.sleep(0.2)

    await open_from_library_menu(koreader_driver, "Refresh mangas")
    contents = await wait_for_text(koreader_driver, "Cannot refresh while offline", timeout=15)
    assert "Cannot refresh while offline" in contents
    await tap_outside(koreader_driver)
    await wait_for_dump(
        koreader_driver,
        lambda c: "Cannot refresh while offline" not in c,
        "offline refresh message to close",
        timeout=15,
    )

    await open_from_library_menu(koreader_driver, "Check for updates")
    contents = await wait_for_text(koreader_driver, "Cannot check for updates while offline", timeout=15)
    assert "Cannot check for updates while offline" in contents
    await tap_outside(koreader_driver)
    await wait_for_dump(
        koreader_driver,
        lambda c: "Cannot check for updates while offline" not in c,
        "offline update message to close",
        timeout=15,
    )
    await koreader_driver._send_ipc_command("set_online")


async def test_backend_recovery_after_server_crash(koreader_driver: KOReaderDriver):
    await koreader_driver.install_source("en.mangapill")
    await koreader_driver.open_library_view()
    await wait_for_text(koreader_driver, "Library", timeout=30)
    def server_pids() -> list[int]:
        found = []
        for pid in pids_for_home(koreader_driver.koreader_home):
            try:
                cmdline = Path(f"/proc/{pid}/cmdline").read_bytes()
            except OSError:
                continue
            argv0 = cmdline.split(b"\x00", 1)[0]
            if argv0.rsplit(b"/", 1)[-1] == b"server":
                found.append(pid)
        return found

    pids = server_pids()
    assert pids, "backend server process not found"
    killed_pid = pids[0]
    os.kill(killed_pid, signal.SIGKILL)
    for _ in range(20):
        if killed_pid not in server_pids():
            break
        await asyncio.sleep(0.1)
    assert killed_pid not in server_pids(), "killed server process still running"

    await click_icon(koreader_driver, "appbar.search")
    await fill_editable(koreader_driver, "houseki no kuni")
    koreader_driver.press_key("enter")
    restarted = []
    for _ in range(40):
        restarted = [pid for pid in server_pids() if pid != killed_pid]
        if restarted:
            break
        await asyncio.sleep(0.5)
    assert restarted, "backend server did not restart"
    contents = await wait_for_dump(
        koreader_driver,
        lambda c: "Search results..." in c or "Library" in c or "error" in c.lower(),
        "search after backend crash",
        timeout=60,
    )
    if "Search results..." not in contents or "No items" in contents:
        await tap_outside(koreader_driver)
        await wait_for_text(koreader_driver, "Library", timeout=15)
        await open_search(koreader_driver, "houseki no kuni")
    assert await items_on_top(koreader_driver)


async def test_add_to_playlist_flow(koreader_driver: KOReaderDriver):
    await koreader_driver.install_source("multi.mangadex")
    await koreader_driver.open_library_view()
    await click_icon(koreader_driver, "column.two")
    await wait_for_text(koreader_driver, "No playlists yet.", timeout=15)
    await click_text(koreader_driver, "New Playlist")
    await wait_for_text(koreader_driver, "Playlist name", timeout=15)
    await fill_editable(koreader_driver, "Favorites")
    koreader_driver.press_key("enter")
    await wait_for_text(koreader_driver, "Favorites", timeout=15)
    await tap_outside(koreader_driver)
    await wait_for_dump(
        koreader_driver,
        lambda c: "New Playlist" not in c,
        "playlist dialog to close",
        timeout=15,
    )

    await open_search(koreader_driver, "houseki no kuni")
    results = await items_on_top(koreader_driver)
    assert results, "expected search results"
    manga_title = results[0]["text"]
    await click_node(koreader_driver, results[0], hold=2.5)
    await click_text(koreader_driver, "Add to Playlist")
    await wait_for_text(koreader_driver, "Favorites", timeout=15)
    await click_text(koreader_driver, "Favorites", exact=True)
    await wait_for_text(koreader_driver, "Added to", timeout=15)
    await tap_outside(koreader_driver)
    await wait_for_dump(
        koreader_driver,
        lambda c: "Added to" not in c,
        "added to playlist message to close",
        timeout=15,
    )

    await click_icon(koreader_driver, "close")
    await koreader_driver.wait_for_event("library_view_shown", timeout=30)
    await click_icon(koreader_driver, "column.two")
    await wait_for_text(koreader_driver, "Favorites", timeout=15)
    await click_text(koreader_driver, "Favorites", exact=True)
    await koreader_driver.wait_for_event("library_view_shown", timeout=30)
    contents = await wait_for_text(koreader_driver, manga_title, timeout=30)
    assert manga_title in contents

    items = await items_on_top(koreader_driver)
    item = next((it for it in items if it.get("text") == manga_title), None)
    assert item is not None, f"{manga_title!r} missing from playlist"
    await click_node(koreader_driver, item, hold=2.5)
    menu = await wait_for_text(koreader_driver, "Remove from Playlist", timeout=15)
    assert "Remove from Library" not in menu
    await click_text(koreader_driver, "Remove from Playlist")
    await wait_for_text(koreader_driver, "Do you want to remove", timeout=15)
    await click_text(koreader_driver, "Remove", exact=True)
    await koreader_driver.wait_for_event("library_view_shown", timeout=30)
    await wait_for_dump(
        koreader_driver,
        lambda c: manga_title not in c and "No mangas found in library" in c,
        "playlist item removal",
        timeout=30,
    )


async def test_playlist_lifecycle(koreader_driver: KOReaderDriver):
    await koreader_driver.open_library_view()
    await click_icon(koreader_driver, "column.two")
    await wait_for_text(koreader_driver, "No playlists yet.", timeout=15)
    await click_text(koreader_driver, "New Playlist")
    await wait_for_text(koreader_driver, "Playlist name", timeout=15)
    await fill_editable(koreader_driver, "Test")
    koreader_driver.press_key("enter")
    await wait_for_text(koreader_driver, "Test", timeout=15)

    await click_text(koreader_driver, "Test", exact=True, hold=2.5)
    await wait_for_text(koreader_driver, "Rename", timeout=15)
    await click_text(koreader_driver, "Rename")
    await wait_for_text(koreader_driver, "Rename Playlist", timeout=15)
    await click_text(koreader_driver, "Cancel", exact=True)
    await wait_for_dump(
        koreader_driver,
        lambda c: "Rename Playlist" not in c and "Rename" not in c,
        "rename playlist dialog to close",
        timeout=15,
    )

    await click_icon(koreader_driver, "column.two")
    await wait_for_text(koreader_driver, "Test", timeout=15)
    await click_text(koreader_driver, "Test", exact=True, hold=2.5)
    await wait_for_text(koreader_driver, "Delete", timeout=15)
    await click_text(koreader_driver, "Delete")
    await wait_for_text(koreader_driver, "Delete playlist", timeout=15)
    await click_text(koreader_driver, "Delete", exact=True)
    await wait_for_text(koreader_driver, "No playlists yet.", timeout=15)
    await tap_outside(koreader_driver)
    await wait_for_dump(
        koreader_driver,
        lambda c: "No playlists yet." not in c,
        "playlist dialog to close",
        timeout=15,
    )


async def test_installed_sources_settings(koreader_driver: KOReaderDriver):
    await koreader_driver.install_source("multi.mangadex")
    await koreader_driver.open_library_view()

    await open_from_library_menu(koreader_driver, "Manage sources")
    await koreader_driver.wait_for_event("installed_sources_listing_shown", timeout=30)
    installed = await items_on_top(koreader_driver)
    assert any("MangaDex" in (item.get("text") or "") for item in installed)

    await click_text(koreader_driver, "MangaDex")
    await wait_for_text(koreader_driver, "Source settings", timeout=30)
    await click_icon(koreader_driver, "close")
    await koreader_driver.wait_for_event("installed_sources_listing_shown", timeout=30)
    await click_icon(koreader_driver, "close")
    await koreader_driver.wait_for_event("library_view_shown", timeout=30)


async def test_available_sources_install_and_uninstall(koreader_driver: KOReaderDriver):
    await koreader_driver.install_source("multi.mangadex")
    await koreader_driver.open_library_view()

    await open_from_library_menu(koreader_driver, "Manage sources")
    await koreader_driver.wait_for_event("installed_sources_listing_shown", timeout=30)
    await click_icon(koreader_driver, "plus")
    await koreader_driver.wait_for_event("available_sources_listing_shown", timeout=60)
    available = await items_on_top(koreader_driver)
    assert any("MangaDex" in (item.get("text") or "") for item in available)

    installable = next(
        (
            item
            for item in available
            if item.get("mandatory") == "\uf019 Installable"
            and len((item.get("entry") or {}).get("source_information", {}).get("languages", {})) == 1
        ),
        None,
    )
    assert installable is not None, "expected an installable single-language source"
    installed_name = installable["entry"]["source_information"]["name"]
    await click_node(koreader_driver, installable)
    await koreader_driver.wait_for_event("source_installed", timeout=120)
    await wait_for_text(koreader_driver, installed_name, timeout=30)
    await wait_for_dump(
        koreader_driver,
        lambda c: "Latest version installed" in c,
        "installed source to show in available listing",
        timeout=15,
    )

    await click_icon(koreader_driver, "close")
    await koreader_driver.wait_for_event("installed_sources_listing_shown", timeout=30)
    installed = await items_on_top(koreader_driver)
    installed_item = next(
        (item for item in installed if installed_name in (item.get("text") or "")),
        None,
    )
    assert installed_item is not None, f"{installed_name!r} missing from installed sources"

    await click_node(koreader_driver, installed_item, hold=2.5)
    await wait_for_text(koreader_driver, "Do you want to remove the", timeout=15)
    await click_text(koreader_driver, "Remove", exact=True)
    await wait_for_dump(
        koreader_driver,
        lambda c: installed_name not in c,
        "source to be removed",
        timeout=15,
    )

    await click_icon(koreader_driver, "close")
    await koreader_driver.wait_for_event("library_view_shown", timeout=30)


async def test_settings_and_tracking_screens(koreader_driver: KOReaderDriver):
    await koreader_driver.open_library_view()

    await open_from_library_menu(koreader_driver, "Settings")
    await wait_for_text(koreader_driver, "Library view mode", timeout=30)

    top = await top_window_tree(koreader_driver)
    assert top is not None, "settings screen did not open"
    row = ui.find_text(top, "Library view mode")
    assert row is not None, "Library view mode row not found"
    await click_node(koreader_driver, row)
    await wait_for_text(koreader_driver, "Base", timeout=15)
    dialog = await top_window_tree(koreader_driver)
    assert dialog is not None, "view mode dialog did not open"
    for option in ("Base", "Cover", "Grid"):
        assert ui.find_text(dialog, option) is not None, f"missing view mode option {option!r}"
    await click_text(koreader_driver, "Close", exact=True)
    await wait_for_dump(koreader_driver, lambda c: "Close" not in c, "view mode dialog to close", timeout=15)
    await back_to_library(koreader_driver)

    await open_from_library_menu(koreader_driver, "Tracking")
    await wait_for_text(koreader_driver, "AniList", timeout=30)
    tracking = await top_window_tree(koreader_driver)
    assert tracking is not None, "tracking screen did not open"
    assert ui.find_text(tracking, "MyAnimeList") is not None
    await click_icon(koreader_driver, "close")
    await koreader_driver.wait_for_event("library_view_shown", timeout=30)


async def test_cookie_sync_screen(koreader_driver: KOReaderDriver):
    await koreader_driver.open_library_view()

    await open_from_library_menu(koreader_driver, "Cookie Sync")
    contents = await wait_for_text(koreader_driver, "Not paired", timeout=30)
    assert "Cookie Sync" in contents
    await click_text(koreader_driver, "Pair Device", exact=True)
    await wait_for_text(koreader_driver, "Enter Telegram Bot Server URL", timeout=15)
    await click_text(koreader_driver, "Cancel", exact=True)
    await wait_for_dump(
        koreader_driver,
        lambda c: "Enter Telegram Bot Server URL" not in c,
        "pairing dialog to close",
        timeout=15,
    )
    await click_icon(koreader_driver, "close")
    await koreader_driver.wait_for_event("library_view_shown", timeout=30)


async def test_task_manager_and_system_resources(koreader_driver: KOReaderDriver):
    await koreader_driver.install_source("multi.mangadex")
    await koreader_driver.open_library_view()

    await open_from_library_menu(koreader_driver, "Task manager")
    contents = await wait_for_text(koreader_driver, "Memory", timeout=30)
    assert "MangaDex" in contents and "Disk" in contents
    await click_icon(koreader_driver, "appbar.settings")
    contents = await wait_for_text(koreader_driver, "Auto refresh", timeout=15)
    assert "Column order & visibility" in contents
    await click_icon(koreader_driver, "chevron.left")
    await wait_for_dump(koreader_driver, lambda c: "Auto refresh" not in c, "task manager settings to close", timeout=15)
    await click_icon(koreader_driver, "close")
    await koreader_driver.wait_for_event("library_view_shown", timeout=30)

    await open_library_menu(koreader_driver)
    await click_text(koreader_driver, "System resources")
    contents = await wait_for_text(koreader_driver, "CPU", timeout=30)
    assert "Cores" in contents and "Process RSS" in contents
    koreader_driver.press_key("esc")
    await wait_for_dump(koreader_driver, lambda c: "Process RSS" not in c, "system resources to close", timeout=15)


async def test_search_result_context_menu(koreader_driver: KOReaderDriver):
    await koreader_driver.install_source("multi.mangadex")
    await koreader_driver.open_library_view()
    await open_search(koreader_driver, "houseki no kuni")

    results = await items_on_top(koreader_driver)
    assert results
    await click_node(koreader_driver, results[0], hold=2.5)
    await wait_for_text(koreader_driver, "Add to Library", timeout=15)
    await tap_outside(koreader_driver)
    await wait_for_dump(koreader_driver, lambda c: "Add to Playlist" not in c, "context menu to close", timeout=15)

    await click_node(koreader_driver, results[0], hold=2.5)
    await click_text(koreader_driver, "Set reading status")
    contents = await wait_for_dump(
        koreader_driver,
        lambda c: "Reading Status" in c or "No statuses available." in c,
        "reading status dialog",
        timeout=15,
    )
    assert "Reading Status" in contents, "expected reading status options to be seeded"
    await click_text(koreader_driver, "Reading", exact=True)
    await wait_for_text(koreader_driver, "Status set to", timeout=15)
    await tap_outside(koreader_driver)
    await wait_for_dump(
        koreader_driver,
        lambda c: "Status set to" not in c and "Reading Status" not in c,
        "status message and dialog to close",
        timeout=15,
    )

    await click_node(koreader_driver, results[0], hold=2.5)
    await click_text(koreader_driver, "Add to Playlist")
    await wait_for_text(koreader_driver, "No playlists yet.", timeout=15)
    await tap_outside(koreader_driver)
    await wait_for_dump(koreader_driver, lambda c: "No playlists yet." not in c, "playlist dialog to close", timeout=15)


async def test_library_context_menu_labels_and_details(koreader_driver: KOReaderDriver):
    manga_title = await add_first_search_result_to_library(
        koreader_driver, "en.mangapill", "houseki no kuni"
    )
    items = await items_on_top(koreader_driver)
    item = next((it for it in items if it.get("text") == manga_title), None)
    assert item is not None, f"{manga_title!r} not in library listing"
    await click_node(koreader_driver, item, hold=2.5)
    contents = await wait_for_text(koreader_driver, "Continue Reading", timeout=15)
    for label in (
        "Continue Reading",
        "Details",
        "Refresh",
        "Mark read",
        "Mark unread",
        "Tracking",
        "Add to Playlist",
        "Set reading status",
        "Sync read chapters",
        "Remove from Library",
    ):
        assert label in contents, f"missing context menu action {label!r}"

    await click_text(koreader_driver, "Details")
    await wait_for_text(koreader_driver, "Source: ", timeout=60)
    await click_icon(koreader_driver, "close")
    await koreader_driver.wait_for_event("library_view_shown", timeout=30)


async def test_library_context_menu_mark_tracking_playlist_status_sync(koreader_driver: KOReaderDriver):
    manga_title = await add_first_search_result_to_library(
        koreader_driver, "en.mangapill", "houseki no kuni"
    )

    await click_text(koreader_driver, manga_title, exact=True, hold=2.5)
    await click_text(koreader_driver, "Mark read")
    await wait_for_text(koreader_driver, "Mark chapters as read or unread", timeout=15)
    await click_text(koreader_driver, "Mark", exact=True)
    await wait_for_text(koreader_driver, "Marked", timeout=30)
    await tap_outside(koreader_driver)
    await wait_for_dump(
        koreader_driver,
        lambda c: "Marked" not in c and "Mark chapters as read or unread" not in c,
        "mark read message to close",
        timeout=15,
    )

    await click_text(koreader_driver, manga_title, exact=True, hold=2.5)
    await click_text(koreader_driver, "Mark unread")
    await wait_for_text(koreader_driver, "Mark chapters as read or unread", timeout=15)
    await click_text(koreader_driver, "Cancel", exact=True)
    await wait_for_dump(
        koreader_driver,
        lambda c: "Mark chapters as read or unread" not in c,
        "mark unread dialog to close",
        timeout=15,
    )

    await click_text(koreader_driver, manga_title, exact=True, hold=2.5)
    await click_text(koreader_driver, "Tracking")
    await wait_for_text(koreader_driver, "Select Tracking Service", timeout=15)
    await tap_outside(koreader_driver)
    await wait_for_dump(
        koreader_driver,
        lambda c: "Select Tracking Service" not in c,
        "tracking service dialog to close",
        timeout=15,
    )

    await click_text(koreader_driver, manga_title, exact=True, hold=2.5)
    await click_text(koreader_driver, "Add to Playlist")
    await wait_for_text(koreader_driver, "No playlists yet.", timeout=15)
    await tap_outside(koreader_driver)
    await wait_for_dump(
        koreader_driver,
        lambda c: "No playlists yet." not in c,
        "playlist dialog to close",
        timeout=15,
    )

    await click_text(koreader_driver, manga_title, exact=True, hold=2.5)
    await click_text(koreader_driver, "Set reading status")
    await wait_for_text(koreader_driver, "Reading Status", timeout=15)
    await click_text(koreader_driver, "Completed", exact=True)
    await wait_for_text(koreader_driver, "Status set to", timeout=15)
    await tap_outside(koreader_driver)
    await wait_for_dump(
        koreader_driver,
        lambda c: "Status set to" not in c,
        "status message to close",
        timeout=15,
    )

    await click_text(koreader_driver, manga_title, exact=True, hold=2.5)
    await click_text(koreader_driver, "Sync read chapters")
    await wait_for_dump(
        koreader_driver,
        lambda c: "Nothing to sync" in c or "Synced " in c,
        "sync read chapters result",
        timeout=30,
    )
    await tap_outside(koreader_driver)
    await wait_for_dump(
        koreader_driver,
        lambda c: "Nothing to sync" not in c and "Synced " not in c,
        "sync message to close",
        timeout=15,
    )


async def test_library_context_menu_refresh_and_remove(koreader_driver: KOReaderDriver):
    manga_title = await add_first_search_result_to_library(
        koreader_driver, "en.mangapill", "houseki no kuni"
    )

    await click_text(koreader_driver, manga_title, exact=True, hold=2.5)
    await click_text(koreader_driver, "Refresh")
    await wait_for_text(koreader_driver, "Refreshed manga", timeout=60)
    await tap_outside(koreader_driver)
    await koreader_driver.wait_for_event("library_view_shown", timeout=30)
    await wait_for_dump(
        koreader_driver,
        lambda c: manga_title in c,
        "library listing after refresh",
        timeout=30,
    )

    await click_text(koreader_driver, manga_title, exact=True, hold=2.5)
    await click_text(koreader_driver, "Remove from Library")
    await wait_for_text(koreader_driver, "Do you want to remove", timeout=15)
    await click_text(koreader_driver, "Remove", exact=True)
    await wait_for_dump(
        koreader_driver,
        lambda c: "No mangas found in library" in c and manga_title not in c,
        "library item removal",
        timeout=30,
    )


async def test_chapter_listing_pagination(koreader_driver: KOReaderDriver):
    await open_chapter_listing(koreader_driver)
    page_info = await wait_for_text(koreader_driver, "Page 1 of", timeout=15)
    assert page_total(page_info) > 1, f"fixture should span multiple pages: {page_info!r}"
    first_page = [item["text"] for item in await items_on_top(koreader_driver)]
    await click_icon(koreader_driver, "chevron.right")
    await wait_for_text(koreader_driver, "Page 2 of", timeout=15)
    second_page = [item["text"] for item in await items_on_top(koreader_driver)]
    assert second_page
    assert second_page != first_page
    await click_icon(koreader_driver, "chevron.left")
    await wait_for_text(koreader_driver, "Page 1 of", timeout=15)
    assert [item["text"] for item in await items_on_top(koreader_driver)] == first_page


async def test_chapter_listing_menus(koreader_driver: KOReaderDriver):
    chapters = await open_chapter_listing(koreader_driver)

    context_labels = ("Open", "Refresh", "Mark read", "Download")
    await click_node(koreader_driver, chapters[0], hold=2.5)
    contents = await wait_for_dump(
        koreader_driver,
        lambda c: all(label in c for label in context_labels),
        "chapter context menu options",
        timeout=15,
    )
    for label in context_labels:
        assert label in contents, f"missing chapter context action {label!r}"
    await tap_outside(koreader_driver)
    await wait_for_dump(koreader_driver, lambda c: "Open" not in c, "chapter context menu to close", timeout=15)

    menu_labels = (
        "Add to Library",
        "Refresh",
        "Details",
        "Tracking",
        "Mark read",
        "Mark unread",
        "Sync read chapters",
        "Resume",
        "Next Chapter",
        "Download unread chapters",
        "Download specific chapters",
    )
    await click_icon(koreader_driver, "appbar.menu")
    contents = await wait_for_dump(
        koreader_driver,
        lambda c: all(label in c for label in menu_labels),
        "chapter menu options",
        timeout=15,
    )
    for label in menu_labels:
        assert label in contents, f"missing chapter menu action {label!r}"
    await tap_outside(koreader_driver)
    await wait_for_dump(koreader_driver, lambda c: "Add to Library" not in c, "chapter menu to close", timeout=15)


async def test_chapter_menu_actions(koreader_driver: KOReaderDriver):
    await open_chapter_listing(koreader_driver)

    await click_icon(koreader_driver, "appbar.menu")
    await click_text(koreader_driver, "Add to Library")
    await wait_for_text(koreader_driver, "Added to library.", timeout=60)
    await tap_outside(koreader_driver)
    await wait_for_dump(koreader_driver, lambda c: "Added to library." not in c, "added message to close", timeout=15)

    await click_icon(koreader_driver, "appbar.menu")
    await click_text(koreader_driver, "Details")
    await wait_for_text(koreader_driver, "Source: ", timeout=60)
    await click_icon(koreader_driver, "close")
    await koreader_driver.wait_for_event("chapter_listing_shown", timeout=60)
    assert await items_on_top(koreader_driver)

    await click_icon(koreader_driver, "appbar.menu")
    await click_text(koreader_driver, "Tracking")
    await wait_for_text(koreader_driver, "Select Tracking Service", timeout=15)
    await tap_outside(koreader_driver)
    await wait_for_dump(koreader_driver, lambda c: "Select Tracking Service" not in c, "tracking dialog to close", timeout=15)

    for action in ("Mark read", "Mark unread"):
        await click_icon(koreader_driver, "appbar.menu")
        await click_text(koreader_driver, action)
        await wait_for_text(koreader_driver, "Mark chapters as read or unread", timeout=15)
        await click_text(koreader_driver, "Cancel", exact=True)
        await wait_for_dump(
            koreader_driver,
            lambda c: "Mark chapters as read or unread" not in c,
            f"{action} dialog to close",
            timeout=15,
        )

    await click_icon(koreader_driver, "appbar.menu")
    await click_text(koreader_driver, "Sync read chapters")
    await wait_for_dump(
        koreader_driver,
        lambda c: "Nothing to sync" in c or "Synced " in c,
        "chapter sync result",
        timeout=30,
    )
    await tap_outside(koreader_driver)
    await wait_for_dump(
        koreader_driver,
        lambda c: "Nothing to sync" not in c and "Synced " not in c,
        "chapter sync message to close",
        timeout=15,
    )

    await click_icon(koreader_driver, "appbar.menu")
    await click_text(koreader_driver, "Download unread chapters")
    await wait_for_text(koreader_driver, "Amount of unread chapters", timeout=15)
    await fill_editable(koreader_driver, "1")
    koreader_driver.press_key("enter")
    await wait_for_text(koreader_driver, "Download complete!", timeout=180)
    await tap_outside(koreader_driver)
    await wait_for_dump(
        koreader_driver,
        lambda c: "Download complete!" not in c and "Downloading chapters" not in c,
        "download job dialog to close",
        timeout=15,
    )
    page_info = await wait_for_text(koreader_driver, "Page 1 of", timeout=15)
    total_pages = page_total(page_info)
    for page in range(2, total_pages + 1):
        await click_icon(koreader_driver, "chevron.right")
        await wait_for_text(koreader_driver, f"Page {page} of", timeout=15)
    chapters = await items_on_top(koreader_driver)
    assert chapters
    await click_node(koreader_driver, chapters[-1], hold=2.5)
    menu = await wait_for_dump(
        koreader_driver,
        lambda c: "Open" in c and "Remove" in c,
        "downloaded chapter context menu",
        timeout=15,
    )
    assert "Remove" in menu
    await tap_outside(koreader_driver)
    await wait_for_dump(koreader_driver, lambda c: "Open" not in c, "chapter context menu to close", timeout=15)
    for _ in range(total_pages - 1):
        await click_icon(koreader_driver, "chevron.left")
    await wait_for_text(koreader_driver, "Page 1 of", timeout=15)

    await click_icon(koreader_driver, "appbar.menu")
    await click_text(koreader_driver, "Download specific chapters")
    await wait_for_text(koreader_driver, "Download the chapters matching", timeout=15)
    await click_text(koreader_driver, "Cancel", exact=True)
    await wait_for_dump(
        koreader_driver,
        lambda c: "Download the chapters matching" not in c,
        "specific download dialog to close",
        timeout=15,
    )

    await click_icon(koreader_driver, "appbar.menu")
    await click_text(koreader_driver, "Refresh")
    await wait_for_text(koreader_driver, "Refreshing chapters", timeout=30)
    await wait_for_dump(
        koreader_driver,
        lambda c: (
            "Refreshing chapters" not in c
            and "Chapter listing" in c
            and "Refresh chapter error" not in c
            and "Chapter listing" in c
        ),
        "chapter menu refresh completion",
        timeout=60,
    )
    assert await items_on_top(koreader_driver)


async def test_chapter_context_actions(koreader_driver: KOReaderDriver):
    chapters = await open_chapter_listing(koreader_driver)

    await click_node(koreader_driver, chapters[0], hold=2.5)
    await click_text(koreader_driver, "Download")
    await wait_for_text(koreader_driver, "Chapter downloaded", timeout=120)
    await tap_outside(koreader_driver)
    await wait_for_dump(koreader_driver, lambda c: "Chapter downloaded" not in c, "download message to close", timeout=15)

    await click_node(koreader_driver, chapters[0], hold=2.5)
    await wait_for_dump(koreader_driver, lambda c: "Remove" in c and "Mark read" in c, "downloaded chapter menu", timeout=15)
    await click_text(koreader_driver, "Remove")
    await wait_for_text(koreader_driver, "Removed chapter", timeout=60)
    await tap_outside(koreader_driver)
    await wait_for_dump(koreader_driver, lambda c: "Removed chapter" not in c, "remove message to close", timeout=15)

    await click_node(koreader_driver, chapters[0], hold=2.5)
    await click_text(koreader_driver, "Mark read")
    await wait_for_dump(koreader_driver, lambda c: "Open" not in c, "mark read menu to close", timeout=15)
    await click_node(koreader_driver, chapters[0], hold=2.5)
    await wait_for_text(koreader_driver, "Mark unread", timeout=15)
    await click_text(koreader_driver, "Mark unread")
    await wait_for_dump(koreader_driver, lambda c: "Open" not in c, "mark unread menu to close", timeout=15)

    await click_node(koreader_driver, chapters[0], hold=2.5)
    await click_text(koreader_driver, "Refresh")
    await wait_for_text(koreader_driver, "Chapter refreshed", timeout=120)
    await tap_outside(koreader_driver)
    await wait_for_dump(koreader_driver, lambda c: "Chapter refreshed" not in c, "refresh message to close", timeout=15)

    await click_node(koreader_driver, chapters[0], hold=2.5)
    await click_text(koreader_driver, "Open")
    await koreader_driver.wait_for_event("manga_reader_shown", timeout=180)
    await wait_for_dump(koreader_driver, lambda contents: ".cbz" in contents, "reader document from context menu", timeout=30)


def page_total(contents: str) -> int:
    match = re.search(r"Page 1 of (\d+)", contents)
    assert match is not None, "page indicator not found"
    return int(match.group(1))


def expected_chapter_name(item: dict[str, Any]) -> str:
    left = item["text"].split(" - ", 1)[0]
    left = left.replace("Chapter ", "Ch. ").replace("Volume ", "Vol. ")
    if ", " in left:
        vol, chap = left.split(", ", 1)
        return vol + " " + chap
    return left


async def test_resume_chapter_reading_after_progress(koreader_driver: KOReaderDriver):
    chapters = await open_chapter_listing(koreader_driver)
    expected = expected_chapter_name(chapters[0])
    await click_node(koreader_driver, chapters[0], hold=2.5)
    await click_text(koreader_driver, "Mark read")
    await wait_for_dump(koreader_driver, lambda c: "Open" not in c, "mark read menu to close", timeout=15)
    await click_icon(koreader_driver, "appbar.menu")
    await click_text(koreader_driver, "Resume")
    prompt = await wait_for_text(koreader_driver, "Resume reading with:", timeout=30)
    assert expected in prompt, f"{expected!r} not in {prompt!r}"
    await click_text(koreader_driver, "Read", exact=True)
    await koreader_driver.wait_for_event("manga_reader_shown", timeout=180)
    await wait_for_dump(koreader_driver, lambda contents: ".cbz" in contents, "reader document", timeout=30)
    await koreader_driver.open_reader_config()
    contents = await wait_for_dump(
        koreader_driver,
        lambda c: expected in c,
        "reader toolbar with resumed chapter",
        timeout=15,
    )
    assert expected in contents


async def test_next_chapter_reading_after_progress(koreader_driver: KOReaderDriver):
    chapters = await open_chapter_listing(koreader_driver)
    assert len(chapters) > 1, "expected multiple chapters"
    marked = expected_chapter_name(chapters[1])
    expected_next = expected_chapter_name(chapters[0])
    await click_node(koreader_driver, chapters[1], hold=2.5)
    await click_text(koreader_driver, "Mark read")
    await wait_for_dump(koreader_driver, lambda c: "Open" not in c, "mark read menu to close", timeout=15)
    await click_icon(koreader_driver, "appbar.menu")
    await click_text(koreader_driver, "Next Chapter")
    prompt = await wait_for_text(koreader_driver, "Next reading with:", timeout=30)
    assert marked not in prompt, f"next chapter prompt reused marked chapter {marked!r}"
    assert expected_next in prompt, f"{expected_next!r} not in {prompt!r}"
    await click_text(koreader_driver, "Read", exact=True)
    await koreader_driver.wait_for_event("manga_reader_shown", timeout=180)
    await wait_for_dump(koreader_driver, lambda contents: ".cbz" in contents, "next chapter reader document", timeout=30)

    await koreader_driver.open_reader_config()
    await wait_for_dump(
        koreader_driver,
        lambda c: "Ch. " in c or "Chapter " in c,
        "reader config toolbar",
        timeout=15,
    )
    config = await top_window_tree(koreader_driver)
    assert config is not None
    chapter_label = next(
        (
            node
            for node in ui.walk(config)
            if isinstance(node.get("text"), str)
            and (node["text"].startswith("Ch. ") or node["text"].startswith("Chapter "))
            and ui.bounds(node) is not None
        ),
        None,
    )
    assert chapter_label is not None, "chapter label not found in reader toolbar"
    assert expected_next in chapter_label["text"], f"{expected_next!r} not in {chapter_label['text']!r}"
    await click_node(koreader_driver, chapter_label)
    await wait_for_text(koreader_driver, "Chapters", timeout=15)
    await click_icon(koreader_driver, "appbar.search")
    await wait_for_text(koreader_driver, "Search chapters", timeout=15)
    await click_text(koreader_driver, "Cancel", exact=True)
    await wait_for_dump(
        koreader_driver,
        lambda c: "Search chapters" not in c,
        "chapter search dialog to close",
        timeout=15,
    )
    await tap_outside(koreader_driver)
    await wait_for_dump(koreader_driver, lambda c: "Chapters" not in c, "chapter popup to close", timeout=15)
