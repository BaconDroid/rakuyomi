use std::collections::HashMap;

use anyhow::{bail, Context, Result};

use crate::{
    chapter_storage::ChapterStorage,
    database::Database,
    model::{Chapter, ChapterId, MangaId},
    usecases::revoke_manga_chapter::revoke_manga_chapter,
};

/// Sets the read state of the chapters selected by `text` (a comma-separated
/// list of chapter numbers and ranges; an empty string selects every
/// chapter). Returns the remaining unread chapter count, when known. When
/// marking as read and `delete_downloaded_after_read` is enabled, the
/// selected chapters' downloaded files are deleted on a best-effort basis.
pub async fn mark_chapters_as_read(
    db: &Database,
    chapter_storage: &ChapterStorage,
    delete_downloaded_after_read: bool,
    manga_id: &MangaId,
    text: &str,
    state: bool,
) -> Result<Option<usize>> {
    let chapters = super::get_cached_manga_chapters(db, chapter_storage, manga_id, false).await?;

    let selected_ids = parse_chapter_ranges(&chapters, text)?;

    let unread_count = db
        .set_chapters_read_state(manga_id, &selected_ids, state)
        .await?;

    if state && delete_downloaded_after_read {
        for chapter_id in &selected_ids {
            let _ = revoke_manga_chapter(chapter_storage, chapter_id, false).await;
        }
    }

    // Mirror to library entries with the same title. Best effort: a failure here
    // must not fail the write the caller asked for, since the local chapter is
    // already marked.
    if state {
        if let Err(err) =
            super::mirror_read_state::mirror_read_state_to_same_title(db, manga_id, &selected_ids)
                .await
        {
            log::warn!("could not mirror read state to the same title: {err:#}");
        }
    }

    Ok(unread_count)
}

fn parse_chapter_ranges(chapters: &[Chapter], text: &str) -> Result<Vec<ChapterId>> {
    if text.trim().is_empty() {
        return Ok(chapters.iter().map(|c| c.information.id.clone()).collect());
    }

    let chapters: HashMap<_, _> = chapters
        .iter()
        .enumerate()
        .map(|(idx, ch)| {
            let key = ch
                .information
                .chapter_number
                .map(|n| n.to_string())
                .unwrap_or(idx.to_string());
            (key, ch)
        })
        .collect();

    // Build a sorted list of all numeric chapter keys (float)
    // This allows range scanning even with decimal chapter numbers
    let mut sorted_keys: Vec<f64> = chapters
        .keys()
        .filter_map(|k| k.parse::<f64>().ok())
        .collect();

    sorted_keys.sort_by(|a, b| a.partial_cmp(b).unwrap());

    let mut output = Vec::<ChapterId>::new();

    for part in text.split(',').map(|s| s.trim()).filter(|s| !s.is_empty()) {
        // Case: range "a-b"
        if let Some((start_raw, stop_raw)) = part.split_once('-') {
            let start = start_raw.trim();
            let stop = stop_raw.trim();

            // Parse as float
            let start_val: f64 = start.parse().context("Invalid float range start")?;
            let stop_val: f64 = stop.parse().context("Invalid float range stop")?;

            if start_val > stop_val {
                bail!("Invalid range {}: start > stop", part);
            }

            // Iterate through sorted chapter keys and select those inside range
            for key in sorted_keys.iter().copied() {
                if key >= start_val && key <= stop_val {
                    let key_s = key.to_string();

                    if let Some(ch) = chapters.get(&key_s) {
                        output.push(ch.information.id.clone());
                    }
                }
            }
        } else {
            // Case: single chapter (float allowed)
            let key = part.trim();

            let ch = chapters
                .get(key)
                .context(format!("Can't find chapter {}", key))?;

            output.push(ch.information.id.clone());
        }
    }

    Ok(output)
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::{model::ChapterInformation, model::MangaInformation};
    use size::Size;
    use tempfile::tempdir;

    fn storage() -> ChapterStorage {
        let dir = tempdir().unwrap();
        ChapterStorage::new(dir.keep(), Size::from_mebibytes(100.0), false).unwrap()
    }

    async fn seed(
        db: &Database,
        source: &str,
        manga: &str,
        title: &str,
        numbers: &[f32],
    ) -> MangaId {
        let manga_id = MangaId::from_strings(source.to_owned(), manga.to_owned());
        db.upsert_cached_manga_information(&[MangaInformation {
            id: manga_id.clone(),
            title: Some(title.to_owned()),
            author: None,
            artist: None,
            cover_url: None,
            viewer: Default::default(),
        }])
        .await
        .unwrap();

        let chapters: Vec<_> = numbers
            .iter()
            .map(|number| ChapterInformation {
                id: ChapterId::new(manga_id.clone(), format!("ch-{number}")),
                title: Some(format!("Chapter {number}")),
                scanlator: None,
                chapter_number: Some(*number),
                volume_number: None,
                last_updated: None,
                thumbnail: None,
                lang: None,
                url: None,
                locked: None,
            })
            .collect();
        db.upsert_cached_chapter_informations(&manga_id, &chapters)
            .await
            .unwrap();
        db.add_manga_to_library(manga_id.clone()).await.unwrap();
        manga_id
    }

    async fn is_read(db: &Database, manga: &MangaId, chapter: &str) -> bool {
        matches!(
            db.find_chapter_state(&ChapterId::new(manga.clone(), chapter.to_owned()))
                .await
                .unwrap(),
            Some(state) if state.read
        )
    }

    #[tokio::test]
    async fn mirrors_a_read_selection_to_a_same_title_entry() {
        let dir = tempdir().unwrap();
        let db = Database::new(&dir.path().join("test.db")).await.unwrap();
        let storage = storage();

        let chikari = seed(&db, "chikari", "a", "Love Letter", &[1.0, 2.0]).await;
        let buddy = seed(&db, "novelbuddy", "b", "Love Letter", &[1.0, 2.0]).await;

        mark_chapters_as_read(&db, &storage, false, &chikari, "1", true)
            .await
            .unwrap();

        assert!(is_read(&db, &buddy, "ch-1").await);
        assert!(!is_read(&db, &buddy, "ch-2").await);
    }

    #[tokio::test]
    async fn marking_unread_does_not_mirror_a_read() {
        let dir = tempdir().unwrap();
        let db = Database::new(&dir.path().join("test.db")).await.unwrap();
        let storage = storage();

        let chikari = seed(&db, "chikari", "a", "Love Letter", &[1.0, 2.0]).await;
        let buddy = seed(&db, "novelbuddy", "b", "Love Letter", &[1.0, 2.0]).await;

        // Both start unread. Marking unread must leave the sibling unread: the
        // mirror is read-only, so the guard is what keeps an unmark from
        // flagging the twin as read.
        mark_chapters_as_read(&db, &storage, false, &chikari, "1", false)
            .await
            .unwrap();

        assert!(!is_read(&db, &chikari, "ch-1").await);
        assert!(!is_read(&db, &buddy, "ch-1").await);
    }

    #[tokio::test]
    async fn unmarking_a_chapter_leaves_a_read_sibling_alone() {
        let dir = tempdir().unwrap();
        let db = Database::new(&dir.path().join("test.db")).await.unwrap();
        let storage = storage();

        let chikari = seed(&db, "chikari", "a", "Love Letter", &[1.0, 2.0]).await;
        let buddy = seed(&db, "novelbuddy", "b", "Love Letter", &[1.0, 2.0]).await;

        mark_chapters_as_read(&db, &storage, false, &chikari, "1", true)
            .await
            .unwrap();
        mark_chapters_as_read(&db, &storage, false, &chikari, "1", false)
            .await
            .unwrap();

        assert!(!is_read(&db, &chikari, "ch-1").await);
        assert!(
            is_read(&db, &buddy, "ch-1").await,
            "unmarking on one entry must never unmark the sibling"
        );
    }
}
