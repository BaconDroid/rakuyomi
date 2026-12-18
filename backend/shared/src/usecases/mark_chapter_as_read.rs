use anyhow::Result;

use crate::{
    chapter_storage::ChapterStorage, database::Database, model::ChapterId,
    usecases::revoke_manga_chapter::revoke_manga_chapter,
};

/// Sets the read state of a single chapter. A `value` of `None` marks the
/// chapter as read (the default action). When the chapter ends up marked as
/// read and `delete_downloaded_after_read` is enabled, its downloaded file is
/// deleted on a best-effort basis; cleanup failures never affect the
/// already-persisted read state.
pub async fn mark_chapter_as_read(
    db: &Database,
    chapter_storage: &ChapterStorage,
    delete_downloaded_after_read: bool,
    id: &ChapterId,
    value: Option<bool>,
) -> Result<()> {
    db.mark_chapter_as_read(id, value).await?;

    let marking_as_read = value.unwrap_or(true);
    if marking_as_read && delete_downloaded_after_read {
        let _ = revoke_manga_chapter(chapter_storage, id, false).await;
    }

    if marking_as_read {
        if let Err(err) = super::mirror_read_state::mirror_read_state_to_same_title(
            db,
            id.manga_id(),
            std::slice::from_ref(id),
        )
        .await
        {
            log::warn!("could not mirror read state to the same title: {err:#}");
        }
    }

    Ok(())
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::model::{ChapterInformation, MangaId, MangaInformation};
    use size::Size;
    use tempfile::tempdir;

    fn storage() -> ChapterStorage {
        let dir = tempdir().unwrap();
        ChapterStorage::new(dir.keep(), Size::from_mebibytes(100.0), false).unwrap()
    }

    async fn seed(db: &Database, source: &str, manga: &str, title: &str, number: f32) -> MangaId {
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

        let chapter = ChapterInformation {
            id: ChapterId::new(manga_id.clone(), format!("ch-{number}")),
            title: Some(format!("Chapter {number}")),
            scanlator: None,
            chapter_number: Some(number),
            volume_number: None,
            last_updated: None,
            thumbnail: None,
            lang: None,
            url: None,
            locked: None,
        };
        db.upsert_cached_chapter_informations(&manga_id, &[chapter])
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
    async fn marks_the_same_chapter_read_on_a_same_title_entry() {
        let dir = tempdir().unwrap();
        let db = Database::new(&dir.path().join("test.db")).await.unwrap();
        let storage = storage();

        let chikari = seed(&db, "chikari", "a", "Love Letter", 5.0).await;
        let buddy = seed(&db, "novelbuddy", "b", "Love Letter", 5.0).await;
        let id = ChapterId::new(chikari.clone(), "ch-5".to_owned());

        mark_chapter_as_read(&db, &storage, false, &id, None)
            .await
            .unwrap();

        assert!(is_read(&db, &buddy, "ch-5").await);
    }

    #[tokio::test]
    async fn marking_unread_does_not_mirror_a_read() {
        let dir = tempdir().unwrap();
        let db = Database::new(&dir.path().join("test.db")).await.unwrap();
        let storage = storage();

        let chikari = seed(&db, "chikari", "a", "Love Letter", 5.0).await;
        let buddy = seed(&db, "novelbuddy", "b", "Love Letter", 5.0).await;
        let id = ChapterId::new(chikari.clone(), "ch-5".to_owned());

        mark_chapter_as_read(&db, &storage, false, &id, Some(false))
            .await
            .unwrap();

        assert!(!is_read(&db, &chikari, "ch-5").await);
        assert!(
            !is_read(&db, &buddy, "ch-5").await,
            "an explicit unmark must not flag the sibling as read"
        );
    }
}
