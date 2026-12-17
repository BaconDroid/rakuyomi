use anyhow::Result;

use crate::{
    database::Database,
    model::{ChapterId, MangaId},
};

/// Marks the same chapters read on every other library entry with an exactly
/// equal title.
///
/// Only `read = true` is mirrored, and only for chapter numbers that exist on
/// the sibling: a chapter absent from one source must never unmark progress made
/// on the other. The remote reading status is deliberately left alone, so this
/// cannot change what a tracking service sees.
///
/// Returns the chapter ids it marked, for logging and for tests.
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

    let numbers = chapter_numbers_of(db, manga_id, read_chapter_ids).await?;
    if numbers.is_empty() {
        return Ok(Vec::new());
    }

    let mut marked = Vec::new();
    for sibling in &siblings {
        let sibling_chapters = db.unread_chapter_ids_by_number(sibling, &numbers).await?;
        if sibling_chapters.is_empty() {
            continue;
        }

        db.set_chapters_read_state_without_status_sync(sibling, &sibling_chapters, true)
            .await?;
        marked.extend(sibling_chapters);
    }

    Ok(marked)
}

/// The chapter numbers of `ids` that belong to `manga_id`, as stored.
async fn chapter_numbers_of(
    db: &Database,
    manga_id: &MangaId,
    ids: &[ChapterId],
) -> Result<Vec<f64>> {
    db.chapter_numbers_for_ids(manga_id, ids).await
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
    async fn never_unmarks_the_sibling() {
        let (_dir, db) = db().await;
        let chikari = seed(&db, "chikari", "a", "Love Letter", &[5.0]).await;
        let buddy = seed(&db, "novelbuddy", "b", "Love Letter", &[5.0]).await;

        mirror_read_state_to_same_title(&db, &chikari, &[chapter_of(&chikari, 5.0)])
            .await
            .unwrap();
        assert!(is_read(&db, &buddy, "ch-5").await);

        // Marking unread locally must not call the mirror at all; and calling it
        // with an empty set must change nothing.
        mirror_read_state_to_same_title(&db, &chikari, &[])
            .await
            .unwrap();

        assert!(
            is_read(&db, &buddy, "ch-5").await,
            "a mirror must never clear read state"
        );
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
}
