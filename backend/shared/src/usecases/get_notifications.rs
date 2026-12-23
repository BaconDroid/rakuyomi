use anyhow::Result;

use crate::{
    chapter_storage::ChapterStorage, database::Database, model::NotificationInformation,
    util::path_to_file_url,
};

pub async fn get_notifications(
    db: &Database,
    chapter_storage: &ChapterStorage,
) -> Result<Vec<NotificationInformation>> {
    let mut notifications = db.get_notifications().await?;

    for notify in &mut notifications {
        if notify.manga_cover.is_none() {
            continue;
        }

        notify.manga_cover = chapter_storage
            .poster_exists(notify.chapter_id.manga_id())
            .and_then(|path| path_to_file_url(&path));
    }

    Ok(notifications)
}
