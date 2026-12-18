use anyhow::Result;

use crate::{
    database::Database,
    model::{ChapterId, MangaId},
};

/// Syncs read state between `manga_id` and every other library entry with an
/// exactly equal title, in both directions.
///
/// Triggered by the user from the entry's menu: reads what is marked read on
/// the triggered entry, what is marked read on each sibling, and marks the
/// matching chapter numbers read on the other side. Returns how many chapter
/// rows were newly marked.
pub async fn sync_read_state_with_same_title(db: &Database, manga_id: &MangaId) -> Result<usize> {
    let siblings = db.get_library_siblings_by_title(manga_id).await?;
    if siblings.is_empty() {
        return Ok(0);
    }

    let mut group = vec![manga_id.clone()];
    group.extend(siblings);

    let mut marked = 0;
    for entry in &group {
        let read_ids = read_chapter_ids_of(db, entry).await?;
        if read_ids.is_empty() {
            continue;
        }
        marked += mirror_read_state_to_same_title(db, entry, &read_ids)
            .await?
            .len();
    }

    Ok(marked)
}

/// The chapter ids of `manga_id` that are currently marked read.
async fn read_chapter_ids_of(db: &Database, manga_id: &MangaId) -> Result<Vec<ChapterId>> {
    let states = db.find_chapter_states_for_manga(manga_id).await?;

    Ok(states
        .into_iter()
        .filter(|(_, state)| state.read)
        .map(|(chapter_id, _)| ChapterId::new(manga_id.clone(), chapter_id))
        .collect())
}

/// Marks the same chapters read on every other library entry with an exactly
/// equal title.
///
/// Only `read = true` is mirrored, and only for chapter numbers that exist on
/// the sibling: a chapter absent from one source must never unmark progress made
/// on the other. The sibling's reading status row is not touched, so an entry the
/// user was not reading does not appear to move.
///
/// A tracking service is not contacted here, but the sibling's own progress
/// snapshot does count mirrored rows, so a later push for that entry reports
/// them. There is no per-chapter record of where a `read` flag came from, so the
/// two cannot be told apart later.
///
/// Returns the chapter ids it marked, which is what a caller needs to invalidate
/// a cached unread count.
pub async fn mirror_read_state_to_same_title(
    db: &Database,
    manga_id: &MangaId,
    read_chapter_ids: &[ChapterId],
) -> Result<Vec<ChapterId>> {
    if read_chapter_ids.is_empty() {
        return Ok(Vec::new());
    }

    let siblings = db.get_library_siblings_by_title(manga_id).await?;
    if siblings.is_empty() {
        return Ok(Vec::new());
    }

    let mut marked = Vec::new();
    for sibling in &siblings {
        let sibling_marked = db
            .mark_chapters_read_matching_numbers(manga_id, read_chapter_ids, sibling)
            .await?;
        marked.extend(sibling_marked);
    }

    Ok(marked)
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::model::ChapterId;
    use tempfile::tempdir;

    async fn seed(
        db: &Database,
        source: &str,
        manga: &str,
        title: &str,
        numbers: &[f64],
    ) -> MangaId {
        let manga_id = MangaId::from_strings(source.to_owned(), manga.to_owned());

        db.upsert_cached_manga_information(&[crate::model::MangaInformation {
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
            .map(|number| crate::model::ChapterInformation {
                id: ChapterId::new(manga_id.clone(), format!("ch-{number}")),
                title: Some(format!("Chapter {number}")),
                scanlator: None,
                chapter_number: Some(*number as f32),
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

    async fn is_read(db: &Database, manga_id: &MangaId, chapter: &str) -> bool {
        let id = ChapterId::new(manga_id.clone(), chapter.to_owned());
        let state = db.find_chapter_state(&id).await.unwrap();

        matches!(state, Some(state) if state.read)
    }

    fn chapter_of(manga_id: &MangaId, number: f64) -> ChapterId {
        ChapterId::new(manga_id.clone(), format!("ch-{number}"))
    }

    async fn db() -> (tempfile::TempDir, Database) {
        let dir = tempdir().unwrap();
        let db = Database::new(&dir.path().join("test.db")).await.unwrap();

        (dir, db)
    }

    #[tokio::test]
    async fn marks_the_same_number_read_on_a_same_title_entry() {
        let (_dir, db) = db().await;
        let chikari = seed(
            &db,
            "chikari",
            "love-letter",
            "Love Letter",
            &[1.0, 2.0, 5.0],
        )
        .await;
        let buddy = seed(
            &db,
            "novelbuddy",
            "love-letter",
            "Love Letter",
            &[1.0, 2.0, 5.0],
        )
        .await;

        mirror_read_state_to_same_title(&db, &chikari, &[chapter_of(&chikari, 5.0)])
            .await
            .unwrap();

        assert!(
            is_read(&db, &buddy, "ch-5").await,
            "chapter 5 must be read on the sibling"
        );
        assert!(
            !is_read(&db, &buddy, "ch-1").await,
            "only the marked chapter may change"
        );
    }

    #[tokio::test]
    async fn skips_a_number_the_sibling_does_not_have() {
        let (_dir, db) = db().await;
        let chikari = seed(&db, "chikari", "love-letter", "Love Letter", &[1.0, 5.0]).await;
        let buddy = seed(&db, "novelbuddy", "love-letter", "Love Letter", &[1.0]).await;

        let marked = mirror_read_state_to_same_title(&db, &chikari, &[chapter_of(&chikari, 5.0)])
            .await
            .unwrap();

        assert!(marked.is_empty(), "nothing exists to mark on the sibling");
        assert!(!is_read(&db, &buddy, "ch-1").await);
    }

    #[tokio::test]
    async fn ignores_a_different_title() {
        let (_dir, db) = db().await;
        let chikari = seed(&db, "chikari", "a", "Love Letter", &[5.0]).await;
        let other = seed(
            &db,
            "novelbuddy",
            "b",
            "Love Letter From the Future",
            &[5.0],
        )
        .await;

        mirror_read_state_to_same_title(&db, &chikari, &[chapter_of(&chikari, 5.0)])
            .await
            .unwrap();

        assert!(
            !is_read(&db, &other, "ch-5").await,
            "titles must match exactly, not approximately"
        );
    }

    #[tokio::test]
    async fn ignores_case_differences() {
        let (_dir, db) = db().await;
        let a = seed(&db, "chikari", "a", "Love Letter", &[5.0]).await;
        let b = seed(&db, "novelbuddy", "b", "love letter", &[5.0]).await;

        mirror_read_state_to_same_title(&db, &a, &[chapter_of(&a, 5.0)])
            .await
            .unwrap();

        assert!(
            !is_read(&db, &b, "ch-5").await,
            "exact equality is the contract; case folding is not applied"
        );
    }

    #[tokio::test]
    async fn an_empty_input_touches_nothing() {
        let (_dir, db) = db().await;
        let chikari = seed(&db, "chikari", "a", "Love Letter", &[5.0]).await;
        let buddy = seed(&db, "novelbuddy", "b", "Love Letter", &[5.0]).await;

        let marked = mirror_read_state_to_same_title(&db, &chikari, &[])
            .await
            .unwrap();

        assert!(marked.is_empty());
        assert!(!is_read(&db, &buddy, "ch-5").await);
    }

    #[tokio::test]
    async fn leaves_an_already_read_sibling_chapter_alone() {
        let (_dir, db) = db().await;
        let chikari = seed(&db, "chikari", "a", "Love Letter", &[5.0]).await;
        let buddy = seed(&db, "novelbuddy", "b", "Love Letter", &[5.0]).await;

        // The sibling already has it read, with a timestamp of its own.
        let already = ChapterId::new(buddy.clone(), "ch-5".to_owned());
        db.upsert_chapter_state(
            &already,
            crate::model::ChapterState {
                read: true,
                last_read: Some(1_000),
            },
        )
        .await
        .unwrap();

        let marked = mirror_read_state_to_same_title(&db, &chikari, &[chapter_of(&chikari, 5.0)])
            .await
            .unwrap();

        assert!(
            marked.is_empty(),
            "an already-read chapter must not be rewritten"
        );

        let state = db.find_chapter_state(&already).await.unwrap().unwrap();
        assert_eq!(
            state.last_read,
            Some(1_000),
            "the sibling's own timestamp must survive the mirror"
        );
    }

    #[tokio::test]
    async fn ignores_entries_outside_the_library() {
        let (_dir, db) = db().await;
        let chikari = seed(&db, "chikari", "a", "Love Letter", &[5.0]).await;
        let buddy = seed(&db, "novelbuddy", "b", "Love Letter", &[5.0]).await;

        db.remove_manga_from_library(buddy.clone()).await.unwrap();

        mirror_read_state_to_same_title(&db, &chikari, &[chapter_of(&chikari, 5.0)])
            .await
            .unwrap();

        assert!(
            !is_read(&db, &buddy, "ch-5").await,
            "a search result the user never followed must not be touched"
        );
    }

    #[tokio::test]
    async fn does_not_move_the_siblings_reading_status() {
        let (_dir, db) = db().await;
        let chikari = seed(&db, "chikari", "a", "Love Letter", &[1.0, 2.0]).await;
        let buddy = seed(&db, "novelbuddy", "b", "Love Letter", &[1.0, 2.0]).await;

        assert_eq!(
            db.find_manga_status_id(&buddy).await.unwrap(),
            Some(1),
            "a fresh library entry starts unread"
        );

        mirror_read_state_to_same_title(&db, &chikari, &[chapter_of(&chikari, 1.0)])
            .await
            .unwrap();

        assert_eq!(
            db.find_manga_status_id(&buddy).await.unwrap(),
            Some(1),
            "mirroring a chapter must not move the other entry's reading status"
        );
    }

    #[tokio::test]
    async fn does_not_match_a_chapter_that_was_renumbered_after_the_lookup() {
        let (_dir, db) = db().await;
        let chikari = seed(&db, "chikari", "a", "Love Letter", &[5.0]).await;
        let buddy = seed(&db, "novelbuddy", "b", "Love Letter", &[5.0]).await;

        // A source refresh renumbers the origin's chapter. The id stays, the
        // number does not, so the number it used to carry is no longer eligible.
        db.upsert_cached_chapter_informations(
            &chikari,
            &[crate::model::ChapterInformation {
                id: ChapterId::new(chikari.clone(), "ch-5".to_owned()),
                title: Some("Chapter 5".to_owned()),
                scanlator: None,
                chapter_number: Some(6.0),
                volume_number: None,
                last_updated: None,
                thumbnail: None,
                lang: None,
                url: None,
                locked: None,
            }],
        )
        .await
        .unwrap();

        mirror_read_state_to_same_title(&db, &chikari, &[chapter_of(&chikari, 5.0)])
            .await
            .unwrap();

        assert!(
            !is_read(&db, &buddy, "ch-5").await,
            "eligibility is decided from the numbers the origin has now, not the ones it had"
        );
    }

    #[tokio::test]
    async fn returns_only_the_chapters_it_actually_marked() {
        let (_dir, db) = db().await;
        let chikari = seed(&db, "chikari", "a", "Love Letter", &[1.0, 2.0]).await;
        let buddy = seed(&db, "novelbuddy", "b", "Love Letter", &[1.0, 2.0]).await;

        let already = ChapterId::new(buddy.clone(), "ch-1".to_owned());
        db.upsert_chapter_state(
            &already,
            crate::model::ChapterState {
                read: true,
                last_read: None,
            },
        )
        .await
        .unwrap();

        let marked = mirror_read_state_to_same_title(
            &db,
            &chikari,
            &[chapter_of(&chikari, 1.0), chapter_of(&chikari, 2.0)],
        )
        .await
        .unwrap();

        assert_eq!(
            marked,
            vec![ChapterId::new(buddy.clone(), "ch-2".to_owned())],
            "an already-read chapter is not reported as newly marked, so a caller can invalidate only what changed"
        );
    }

    #[tokio::test]
    async fn syncs_both_directions_with_the_same_title() {
        let (_dir, db) = db().await;
        let chikari = seed(&db, "chikari", "a", "Love Letter", &[1.0, 2.0, 3.0]).await;
        let buddy = seed(&db, "novelbuddy", "b", "Love Letter", &[1.0, 2.0, 3.0]).await;

        // Each entry knows a chapter the other does not.
        db.mark_chapter_as_read(&chapter_of(&chikari, 2.0), Some(true))
            .await
            .unwrap();
        db.mark_chapter_as_read(&chapter_of(&buddy, 1.0), Some(true))
            .await
            .unwrap();

        sync_read_state_with_same_title(&db, &chikari)
            .await
            .unwrap();

        assert!(
            is_read(&db, &buddy, "ch-2").await,
            "what the triggered entry has read reaches the sibling"
        );
        assert!(
            is_read(&db, &chikari, "ch-1").await,
            "what the sibling has read reaches the triggered entry"
        );
        assert!(!is_read(&db, &chikari, "ch-3").await);
        assert!(!is_read(&db, &buddy, "ch-3").await);
    }

    #[tokio::test]
    async fn syncs_through_a_sibling_added_with_its_own_progress() {
        let (_dir, db) = db().await;
        let chikari = seed(&db, "chikari", "a", "Love Letter", &[1.0, 2.0]).await;
        let buddy = seed(&db, "novelbuddy", "b", "Love Letter", &[1.0, 2.0]).await;

        db.mark_chapter_as_read(&chapter_of(&buddy, 2.0), Some(true))
            .await
            .unwrap();

        let marked = sync_read_state_with_same_title(&db, &chikari)
            .await
            .unwrap();

        assert_eq!(marked, 1, "only the newly marked row is counted");
        assert!(is_read(&db, &chikari, "ch-2").await);
    }

    #[tokio::test]
    async fn syncing_without_a_same_title_entry_does_nothing() {
        let (_dir, db) = db().await;
        let chikari = seed(&db, "chikari", "a", "Love Letter", &[1.0]).await;
        seed(&db, "novelbuddy", "b", "Other Title", &[1.0]).await;

        db.mark_chapter_as_read(&chapter_of(&chikari, 1.0), Some(true))
            .await
            .unwrap();

        let marked = sync_read_state_with_same_title(&db, &chikari)
            .await
            .unwrap();

        assert_eq!(marked, 0);
    }
}
