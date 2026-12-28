use std::io::{Cursor, Seek};
use std::path::{Path, PathBuf};
use std::sync::atomic::{AtomicU64, Ordering};
use std::sync::{Arc, RwLock};
use std::{fs, future::Future};

use anyhow::{anyhow, Context, Result};
use base64::{engine::general_purpose, Engine as _};
use image::ImageReader;
use log::debug;
use sha2::{Digest, Sha256};
use size::Size;
use tempfile::NamedTempFile;
use tokio_util::sync::CancellationToken;
use walkdir::{DirEntry, WalkDir};

use reqwest::Request;

use crate::model::{ChapterId, MangaId};
use crate::source::decode_image::{decode_argb_to_rgb, decode_image_fast, encode_rgb_to_jpeg};

const CHAPTER_FILE_EXTENSION: [&str; 2] = ["cbz", "epub"];

pub struct ChapterStorage {
    /// Persistent download path. Copies share it, so an in-flight download job
    /// follows a settings change instead of finishing into the old directory.
    downloads_folder_path: Arc<RwLock<PathBuf>>,
    ram_enabled: bool,
    /// Size of the tmpfs mount, kept so a path change can remount it in the
    /// new location.
    ram_size_mb: Option<usize>,
    tmpfs_mount_error: Option<String>,
    storage_size_limit: Arc<AtomicU64>,
    cached_storage_size: Arc<AtomicU64>,
    persist_lock: Arc<tokio::sync::Mutex<()>>,
}

/// Snapshot of the poster directory contents keyed by poster filename.
pub struct PosterIndex {
    dir: PathBuf,
    files: std::collections::HashSet<String>,
}

impl PosterIndex {
    /// Returns the local poster path for a manga when the indexed directory contains it.
    pub fn path_for(&self, manga_id: &MangaId) -> Option<PathBuf> {
        let file_name = ChapterStorage::poster_file_name(manga_id);
        self.files
            .contains(&file_name)
            .then(|| self.dir.join(file_name))
    }
}

impl Clone for ChapterStorage {
    fn clone(&self) -> Self {
        Self {
            downloads_folder_path: Arc::clone(&self.downloads_folder_path),
            ram_enabled: self.ram_enabled,
            ram_size_mb: self.ram_size_mb,
            tmpfs_mount_error: self.tmpfs_mount_error.clone(),
            storage_size_limit: Arc::clone(&self.storage_size_limit),
            cached_storage_size: Arc::clone(&self.cached_storage_size),
            persist_lock: Arc::clone(&self.persist_lock),
        }
    }
}

impl ChapterStorage {
    /// Current persistent downloads directory.
    fn downloads_folder(&self) -> PathBuf {
        // A poisoned lock means another thread panicked while writing the path,
        // not that the path is invalid, so recover the value instead of
        // propagating the panic into every download.
        self.downloads_folder_path
            .read()
            .unwrap_or_else(|poisoned| poisoned.into_inner())
            .clone()
    }

    fn size_limit(&self) -> Size {
        Size::from_bytes(self.storage_size_limit.load(Ordering::Relaxed))
    }

    fn subtract_stored_size(&self, bytes: u64) {
        let _ =
            self.cached_storage_size
                .try_update(Ordering::Relaxed, Ordering::Relaxed, |current| {
                    Some(current.saturating_sub(bytes))
                });
    }

    pub fn set_storage_size_limit(&self, limit: Size) {
        self.storage_size_limit
            .store(limit.bytes().max(0) as u64, Ordering::Relaxed);
    }

    pub fn new(
        downloads_folder_path: PathBuf,
        storage_size_limit: Size,
        ram_enabled: bool,
    ) -> Result<Self> {
        fs::create_dir_all(&downloads_folder_path)
            .with_context(|| "while trying to ensure chapter storage exists")?;

        let mut folders = vec![
            downloads_folder_path.clone(),
            downloads_folder_path.join(".posters"),
        ];
        if let Some(tmpfs) = tmpfs_sibling(&downloads_folder_path) {
            folders.push(tmpfs);
        }
        for folder in folders {
            if let Err(err) = Self::cleanup_orphan_temp_files(&folder) {
                log::warn!(
                    "Failed to sweep orphan temporary downloads in {}: {}",
                    folder.display(),
                    err
                );
            }
        }

        let storage = Self {
            downloads_folder_path: Arc::new(RwLock::new(downloads_folder_path)),
            ram_enabled,
            ram_size_mb: None,
            tmpfs_mount_error: None,
            storage_size_limit: Arc::new(AtomicU64::new(storage_size_limit.bytes().max(0) as u64)),
            cached_storage_size: Arc::new(AtomicU64::new(0)),
            persist_lock: Arc::new(tokio::sync::Mutex::new(())),
        };
        storage.refresh_storage_size();

        Ok(storage)
    }

    /// Remove orphan temporary downloads left behind when a download was
    /// interrupted (e.g. backend OOM-killed). `NamedTempFile::new_in` creates
    /// regular files named `.tmp` + 6 alphanumeric characters in the downloads
    /// folder; only entries of that exact shape are swept, so anything else a
    /// user keeps there is left alone.
    fn cleanup_orphan_temp_files(downloads_folder_path: &Path) -> Result<()> {
        use log::warn;

        let entries = match fs::read_dir(downloads_folder_path) {
            Ok(entries) => entries,
            Err(err) if err.kind() == std::io::ErrorKind::NotFound => return Ok(()),
            Err(err) => return Err(err.into()),
        };

        for entry in entries {
            let entry = entry?;
            let is_regular_file = match entry.file_type() {
                Ok(file_type) => file_type.is_file(),
                Err(err) => {
                    warn!(
                        "Failed to inspect {} while sweeping orphans: {}",
                        entry.path().display(),
                        err
                    );
                    false
                }
            };
            let is_temp_name = entry
                .file_name()
                .to_str()
                .is_some_and(is_tempfile_generated_name);

            if is_regular_file && is_temp_name {
                let path = entry.path();
                if let Err(e) = fs::remove_file(&path) {
                    warn!(
                        "Failed to remove orphan temp file {}: {}",
                        path.display(),
                        e
                    );
                }
            }
        }
        Ok(())
    }

    /// Switch to RAM-backed tmpfs storage.
    /// tmpfs is mounted at `<parent_of_downloads>/tmpfs/`.
    /// If already mounted, remounts with the new size.
    /// Returns an error (e.g. `EPERM` — need root) on failure.
    #[cfg(target_os = "linux")]
    pub fn enable_ram(&mut self, size_mb: usize) -> Result<()> {
        let ram_path = self.tmpfs_path();

        let result = self.mount_ram_at(&ram_path, size_mb);
        if result.is_err() {
            self.ram_enabled = false;
        }

        result
    }

    /// Mounts (or remounts) RAM storage at `ram_path`.
    ///
    /// Sets the RAM flags only on success, so a caller that must stay
    /// transactional can propagate the error with nothing changed.
    #[cfg(target_os = "linux")]
    fn mount_ram_at(&mut self, ram_path: &Path, size_mb: usize) -> Result<()> {
        match Self::mount_or_remount(ram_path, size_mb) {
            Ok(()) => {
                self.tmpfs_mount_error = None;
                self.ram_enabled = true;
                self.ram_size_mb = Some(size_mb);

                Ok(())
            }
            Err(err) => {
                self.tmpfs_mount_error = Some(format!("{err:#}"));

                Err(err)
            }
        }
    }

    /// Mounts tmpfs at `ram_path`, remounting when something is already there.
    #[cfg(target_os = "linux")]
    fn mount_or_remount(ram_path: &Path, size_mb: usize) -> Result<()> {
        use log::info;
        use nix::errno::Errno;
        use nix::mount::MsFlags;

        fs::create_dir_all(ram_path).with_context(|| {
            format!(
                "failed to create tmpfs mount point at {}",
                ram_path.display()
            )
        })?;

        let mounted = match Self::try_mount(ram_path, size_mb, MsFlags::empty()) {
            Ok(()) => {
                info!("mounted tmpfs at {}", ram_path.display());

                Ok(())
            }
            Err(Errno::EBUSY) => {
                info!("tmpfs already mounted, attempting remount instead...");
                Self::try_mount(ram_path, size_mb, MsFlags::MS_REMOUNT)
                    .map(|()| {
                        info!("remounted tmpfs at {}", ram_path.display());
                    })
                    .map_err(|e| anyhow::anyhow!("remount failed: {e}"))
            }
            Err(e) => Err(anyhow::anyhow!("mount failed: {e}")),
        };

        if let Err(err) = &mounted {
            log::warn!("failed to mount tmpfs at {}: {err}", ram_path.display());
        }

        mounted
    }

    /// A single `mount(2)` attempt; `EBUSY` is reported back to the caller.
    #[cfg(target_os = "linux")]
    fn try_mount(
        ram_path: &Path,
        size_mb: usize,
        flags: nix::mount::MsFlags,
    ) -> Result<(), nix::errno::Errno> {
        use nix::mount::mount;

        let mount_opts = format!("size={size_mb}M");
        mount(
            Some("tmpfs"),
            ram_path,
            Some("tmpfs"),
            flags,
            Some(mount_opts.as_str()),
        )
    }

    #[cfg(target_os = "android")]
    pub fn enable_ram(&mut self, _size_mb: usize) -> Result<()> {
        // Leave the same state as the other unsupported platform: a settings file
        // carried from a Linux device may say RAM is on, and `path_for_chapter`
        // must not then target an unmounted `tmpfs` directory.
        self.ram_enabled = false;
        self.ram_size_mb = None;

        Err(anyhow::anyhow!("Not implemented for Android"))
    }

    #[cfg(all(not(target_os = "linux"), not(target_os = "android")))]
    pub fn enable_ram(&mut self, _size_mb: usize) -> Result<()> {
        self.ram_enabled = false;
        Err(anyhow::anyhow!(
            "RAM-backed storage is only supported on Linux"
        ))
    }

    /// Switch back to persistent disk storage.
    /// Unmounts the tmpfs if it was mounted.
    #[cfg(target_os = "linux")]
    pub fn disable_ram(&mut self) {
        use log::{info, warn};
        use nix::mount::umount;
        if !self.ram_enabled {
            return;
        }
        let ram_path = self.tmpfs_path();
        if let Err(e) = umount(&ram_path) {
            warn!("failed to unmount tmpfs at {}: {e}", ram_path.display());
        } else {
            info!("unmounted tmpfs at {}", ram_path.display());
        }
        let _ = fs::remove_dir(&ram_path);
        self.ram_enabled = false;
        self.ram_size_mb = None;
        self.tmpfs_mount_error = None;
    }

    #[cfg(not(target_os = "linux"))]
    pub fn disable_ram(&mut self) {
        self.ram_enabled = false;
        self.ram_size_mb = None;
        self.tmpfs_mount_error = None;
    }

    /// Returns `true` when writing to tmpfs instead of persistent storage.
    pub fn is_ram_enabled(&self) -> bool {
        self.ram_enabled
    }

    /// Returns the last tmpfs mount error, if any.
    pub fn tmpfs_mount_error(&self) -> Option<&str> {
        self.tmpfs_mount_error.as_deref()
    }

    pub async fn clean_tmpfs(&self) -> Result<()> {
        if !self.ram_enabled {
            return Ok(());
        }

        let ram_path = self.tmpfs_path();
        let mut entries = tokio::fs::read_dir(&ram_path).await?;

        while let Some(entry) = entries.next_entry().await? {
            let path = entry.path();
            let file_type = entry.file_type().await?;

            if file_type.is_dir() {
                tokio::fs::remove_dir_all(&path).await?;
            } else {
                tokio::fs::remove_file(&path).await?;
            }
        }

        Ok(())
    }

    pub async fn evict_tmpfs_older_than_current(
        &self,
        current_chapter_id: &ChapterId,
        is_novel: bool,
    ) -> Result<u64> {
        if !self.ram_enabled {
            return Ok(0);
        }
        let current_path = self.path_for_chapter(current_chapter_id, is_novel, true);
        if !current_path.exists() {
            return Ok(0);
        }
        let current_mtime = tokio::fs::metadata(&current_path).await?.modified()?;

        let mut freed = 0u64;
        for entry in WalkDir::new(self.tmpfs_path())
            .into_iter()
            .filter_map(|e| e.ok())
        {
            if !entry.file_type().is_file() {
                continue;
            }
            let path = entry.path();
            if path == current_path {
                continue;
            }
            if let Ok(meta) = tokio::fs::metadata(path).await {
                if let Ok(mtime) = meta.modified() {
                    if mtime < current_mtime {
                        let size = meta.len();
                        let _ = tokio::fs::remove_file(path).await;
                        freed += size;
                    }
                }
            }
        }
        Ok(freed)
    }

    pub async fn tmpfs_full_storage(&self) -> Result<bool> {
        // if tmpfs free < 4kb return true
        if !self.ram_enabled {
            return Ok(false);
        }

        #[cfg(not(target_os = "android"))]
        match nix::sys::statfs::statfs(&self.tmpfs_path()) {
            Ok(stats) => Ok((stats.blocks_available() * (stats.block_size() as u64)) < 4096),
            Err(_) => Ok(false),
        }

        #[cfg(target_os = "android")]
        Ok(false)
    }

    /// tmpfs mount path — sibling of `downloads_folder_path`.
    pub fn tmpfs_path(&self) -> PathBuf {
        let current = self.downloads_folder();
        current.parent().unwrap_or(&current).join("tmpfs")
    }

    /// Persistent downloads storage path.
    pub fn downloads_path(&self) -> PathBuf {
        self.downloads_folder()
    }

    pub fn collect_all_files(&self, depth: usize) -> std::collections::HashSet<PathBuf> {
        WalkDir::new(self.downloads_folder().as_path())
            .max_depth(depth)
            .into_iter()
            .filter_map(Result::ok)
            .filter(|entry| entry.path().is_file())
            .filter(|entry| {
                if let Some(ext) = entry.path().extension().and_then(|e| e.to_str()) {
                    matches!(ext.to_lowercase().as_str(), "cbz" | "epub")
                } else {
                    false
                }
            })
            .map(|entry| entry.path().to_path_buf())
            .collect()
    }

    pub async fn delete_filename(&self, filename: String, tmpfs: bool) -> std::io::Result<()> {
        let parent = if tmpfs {
            if self.ram_enabled {
                self.tmpfs_path()
            } else {
                return Err(std::io::Error::new(
                    std::io::ErrorKind::PermissionDenied,
                    "tmpfs is not enabled",
                ));
            }
        } else {
            self.downloads_folder()
        };

        let file_path = parent.join(&filename);
        let canonical = tokio::fs::canonicalize(&file_path).await?;
        let base = tokio::fs::canonicalize(&parent).await?;
        if !canonical.starts_with(&base) {
            return Err(std::io::Error::new(
                std::io::ErrorKind::PermissionDenied,
                "path traversal denied",
            ));
        }
        // Get metadata before removal. Only persistent chapter files are
        // counted: not tmpfs files and not the `.errors` sidecars.
        let counted = !tmpfs
            && file_path
                .extension()
                .and_then(|ext| ext.to_str())
                .is_some_and(|ext| CHAPTER_FILE_EXTENSION.contains(&ext));
        let file_size = if counted {
            std::fs::metadata(&file_path).ok().map(|m| m.len())
        } else {
            None
        };

        // Perform the deletion
        tokio::fs::remove_file(&file_path).await?;

        // Remove the .sdr directory that KOReader creates alongside files
        let _ = tokio::fs::remove_dir_all(sdr_path(&file_path)).await;

        // Update cache only after successful removal
        if let Some(size) = file_size {
            self.subtract_stored_size(size);
        }

        Ok(())
    }

    fn poster_dir(&self) -> PathBuf {
        self.downloads_folder().join(".posters")
    }

    fn poster_file_name(manga_id: &MangaId) -> String {
        let mut hasher = Sha256::new();
        hasher.update(manga_id.source_id().value().as_bytes());
        hasher.update(manga_id.value().as_bytes());
        format!(
            "{}.jpg",
            general_purpose::URL_SAFE_NO_PAD.encode(hasher.finalize())
        )
    }

    fn path_for_poster(&self, manga_id: &MangaId) -> PathBuf {
        self.poster_dir().join(Self::poster_file_name(manga_id))
    }

    /// Returns the local poster path for a manga, if one exists.
    pub fn poster_exists(&self, manga_id: &MangaId) -> Option<PathBuf> {
        let file = self.path_for_poster(manga_id);

        if file.exists() {
            Some(file)
        } else {
            None
        }
    }

    /// Scans the poster directory once so listings can resolve covers without
    /// one filesystem lookup per manga. The returned index fails closed on a
    /// missing directory and logs other read errors.
    pub async fn poster_index(&self) -> PosterIndex {
        let dir = self.poster_dir();
        let mut files = std::collections::HashSet::new();
        match tokio::fs::read_dir(&dir).await {
            Ok(mut entries) => loop {
                match entries.next_entry().await {
                    Ok(Some(entry)) => {
                        if let Ok(name) = entry.file_name().into_string() {
                            files.insert(name);
                        }
                    }
                    Ok(None) => break,
                    Err(err) => {
                        log::warn!(
                            "Failed to read poster index entry in {}: {}",
                            dir.display(),
                            err
                        );
                        break;
                    }
                }
            },
            Err(err) if err.kind() == std::io::ErrorKind::NotFound => {}
            Err(err) => {
                log::warn!("Failed to read poster index in {}: {}", dir.display(), err);
            }
        }
        PosterIndex { dir, files }
    }

    pub async fn cached_poster<F, Fut>(
        &self,
        token: &CancellationToken,
        manga_id: &MangaId,
        req: F,
    ) -> Result<PathBuf>
    where
        F: Fn() -> Fut,
        Fut: Future<Output = Result<Request>>,
    {
        let file = self.path_for_poster(manga_id);
        if let Some(parent) = file.parent() {
            tokio::fs::create_dir_all(parent).await?;
        }
        if file.exists() {
            return Ok(file);
        }

        let client = crate::tls::client_builder()
            .timeout(std::time::Duration::from_secs(30))
            .build()?;
        let bytes = tokio::select! {
            _ = token.cancelled() => Err(anyhow::anyhow!("cancelled")),
            result = async {
                let req = req().await?;
                let res = client.execute(req).await?.error_for_status()?;
                let bytes = res.bytes().await?;
                Ok(bytes)
            } => result,
        }?;

        let jpeg_data =
            tokio::task::spawn_blocking(move || Self::convert_image_data_to_jpeg(&bytes))
                .await
                .context("spawn_blocking panicked in JPEG conversion")??;

        let file_for_write = file.clone();
        tokio::task::spawn_blocking(move || -> Result<()> {
            use std::io::Write as _;

            let parent = file_for_write
                .parent()
                .context("poster path has no parent directory")?;
            let mut temporary =
                NamedTempFile::new_in(parent).context("failed to create temporary poster file")?;
            temporary.write_all(&jpeg_data)?;
            temporary
                .persist(&file_for_write)
                .map_err(|err| err.error)?;
            Ok(())
        })
        .await
        .context("spawn_blocking panicked while writing poster")??;

        Ok(file)
    }

    fn convert_image_data_to_jpeg(data: &[u8]) -> Result<Vec<u8>> {
        const MAX_POSTER_HEIGHT: u32 = 512;
        let (width, height, rgb_pixels) = {
            if let Some(data) = decode_image_fast(data) {
                let image = data?;

                let rgb_pixels = decode_argb_to_rgb(image.width, image.height, &image.data)?;
                (image.width as u32, image.height as u32, rgb_pixels)
            }
            // fallback with image
            else {
                let cursor = Cursor::new(data);
                let rgb_img = ImageReader::new(cursor)
                    .with_guessed_format()
                    .ok()
                    .and_then(|r| r.decode().ok())
                    .map(|img| img.to_rgb8())
                    .context("decode failed")?;

                let width = rgb_img.width();
                let height = rgb_img.height();

                (width, height, rgb_img.to_vec())
            }
        };

        let (width, height, rgb_pixels) =
            Self::resize_poster(width, height, rgb_pixels, MAX_POSTER_HEIGHT)?;

        encode_rgb_to_jpeg(width, height, &rgb_pixels)
    }

    fn resize_poster(
        width: u32,
        height: u32,
        rgb_pixels: Vec<u8>,
        max_height: u32,
    ) -> Result<(u32, u32, Vec<u8>)> {
        if height <= max_height {
            return Ok((width, height, rgb_pixels));
        }
        let target_height = max_height;
        let target_width = ((u64::from(width) * u64::from(target_height) + u64::from(height) / 2)
            / u64::from(height))
        .max(1) as u32;
        let expected_len = width as usize * height as usize * 3;
        if rgb_pixels.len() != expected_len {
            anyhow::bail!(
                "RGB buffer length {} does not match {}x{} image",
                rgb_pixels.len(),
                width,
                height
            );
        }
        let img = image::RgbImage::from_raw(width, height, rgb_pixels)
            .context("failed to create RGB image buffer")?;
        let resized = image::imageops::resize(
            &img,
            target_width,
            target_height,
            image::imageops::FilterType::Triangle,
        );
        Ok((target_width, target_height, resized.into_raw()))
    }

    pub fn get_stored_chapter_and_errors(
        &self,
        id: &ChapterId,
        use_ram: bool,
    ) -> anyhow::Result<
        Option<(
            PathBuf,
            Option<Vec<crate::chapter_downloader::DownloadError>>,
        )>,
    > {
        if let Some(path) = self.get_stored_chapter(id, use_ram) {
            let file_errors = self.errors_source_path(&path)?;

            let errors = match std::fs::read(&file_errors) {
                Ok(buffer) => {
                    serde_json::from_slice::<Vec<crate::chapter_downloader::DownloadError>>(&buffer)
                        .ok()
                }
                Err(_) => None,
            };

            return Ok(Some((path, errors)));
        }

        Ok(None)
    }

    pub fn get_stored_chapter(&self, id: &ChapterId, use_ram: bool) -> Option<PathBuf> {
        let new_path = self.path_for_chapter(id, false, use_ram);
        if new_path.exists() {
            return Some(new_path);
        }

        let new_path_novel = self.path_for_chapter(id, true, use_ram);
        if new_path_novel.exists() {
            return Some(new_path_novel);
        }

        if use_ram {
            return None;
        }

        // Backwards compatibility: check the old path format
        let old_path = self.path_for_chapter_legacy(id, false);
        if old_path.exists() {
            return Some(old_path);
        }

        let old_path_novel = self.path_for_chapter_legacy(id, true);
        if old_path_novel.exists() {
            Some(old_path_novel)
        } else {
            None
        }
    }

    pub fn get_path_to_store_chapter(
        &self,
        id: &ChapterId,
        is_novel: bool,
        use_ram: bool,
    ) -> PathBuf {
        // New chapters should always use the new path format
        self.path_for_chapter(id, is_novel, use_ram)
    }

    pub fn errors_source_path(&self, path: &std::path::Path) -> anyhow::Result<std::path::PathBuf> {
        let parent = path
            .parent()
            .ok_or_else(|| anyhow::anyhow!(".errors file has no parent directory"))?;

        let file_stem = path
            .file_stem()
            .ok_or_else(|| anyhow::anyhow!(".errors file has no filename stem"))?
            .to_str()
            .ok_or_else(|| anyhow::anyhow!("Filename is not valid UTF-8"))?;

        let meta_name = format!(".{}.errors", file_stem);

        Ok(parent.join(meta_name))
    }

    // FIXME depending on `NamedTempFile` here is pretty ugly
    pub async fn persist_chapter(
        &self,
        id: &ChapterId,
        is_novel: bool,
        temporary_file: NamedTempFile,
        errors: &Vec<crate::chapter_downloader::DownloadError>,
        use_ram: bool,
    ) -> Result<PathBuf> {
        let _persist_guard = self.persist_lock.lock().await;
        let to_ram = use_ram && self.ram_enabled;
        let storage_size_limit = self.size_limit();
        let mut current_size = self.cached_storage_size();
        let persisted_chapter_size = Size::from_bytes(temporary_file.as_file().metadata()?.len());

        while !to_ram && current_size + persisted_chapter_size > storage_size_limit {
            debug!(
                "persist_chapter: current storage is {current_size}/{storage_size_limit}, new \
                persisted chapter is {persisted_chapter_size}, attempting to evict"
            );

            let evicted_bytes = self
                .evict_least_recently_modified_chapter()
                .await
                .with_context(|| format!(
                    "while attempting to bring the storage size under the {storage_size_limit} limit (current size: {current_size}, persisted chapter size: {persisted_chapter_size})",
                ))?;

            if evicted_bytes == 0 {
                break;
            }
            let current_bytes = current_size.bytes() as u64;
            current_size = Size::from_bytes(current_bytes.saturating_sub(evicted_bytes));
            self.subtract_stored_size(evicted_bytes);
        }

        // Persist using the new path format
        let path = self.path_for_chapter(id, is_novel, use_ram);
        Self::persist_into(temporary_file, &path)?;

        // Update cache with new file size
        if !to_ram {
            if let Ok(metadata) = std::fs::metadata(&path) {
                self.cached_storage_size
                    .fetch_add(metadata.len(), Ordering::Relaxed);
            }
        }

        if !errors.is_empty() {
            let _ = std::fs::write(
                &self.errors_source_path(&path)?,
                serde_json::to_vec(&errors)?,
            );
        } else {
            let _ = std::fs::remove_file(&self.errors_source_path(&path)?);
        }

        Ok(path)
    }

    /// Publishes `path` without attempting to remount RAM storage.
    ///
    /// For a rollback: the running backend must end up on the directory the
    /// settings file still names, even when the RAM remount for it fails. RAM is
    /// dropped for the session rather than leaving the storage on an unsaved
    /// directory, which would strand every chapter written until restart.
    pub fn restore_downloads_path(&mut self, path: PathBuf) {
        // Unmount anything that was mounted for the directory being abandoned.
        // `disable_ram` resolves the mount point from the current path, so this
        // has to run before the path is republished; otherwise the mount stays
        // in the namespace with nothing referencing it, and `ram_enabled` false
        // means no later call will clean it up.
        self.disable_ram();

        *self
            .downloads_folder_path
            .write()
            .unwrap_or_else(|poisoned| poisoned.into_inner()) = path;

        self.refresh_storage_size();

        self.ram_enabled = false;
        self.ram_size_mb = None;
        self.tmpfs_mount_error = None;
    }

    /// Moves a finished download into place.
    ///
    /// The temporary file is created next to the destination, so the rename is
    /// same-filesystem unless the storage path changed under the job. In that
    /// case the rename fails with `EXDEV`; copy instead.
    ///
    /// The copy goes through a second temporary file in the destination
    /// directory and is published with a rename, so a failed or interrupted
    /// copy never leaves a partial file at the final path, and a symlink at the
    /// final name cannot redirect the write.
    fn persist_into(temporary_file: NamedTempFile, path: &Path) -> Result<()> {
        let destination_dir = path
            .parent()
            .ok_or_else(|| anyhow!("destination {} has no parent", path.display()))?;

        match temporary_file.persist(path) {
            Ok(_) => Ok(()),
            Err(err) if err.error.kind() == std::io::ErrorKind::CrossesDevices => {
                let mut source = err.file;
                // The CBZ writer leaves the cursor at the end of the file.
                source
                    .as_file_mut()
                    .seek(std::io::SeekFrom::Start(0))
                    .with_context(|| "while rewinding the staged chapter")?;

                let mut staged = NamedTempFile::new_in(destination_dir).with_context(|| {
                    format!("while staging a copy in {}", destination_dir.display())
                })?;
                std::io::copy(&mut source, &mut staged)
                    .with_context(|| format!("while copying into {}", path.display()))?;
                staged
                    .persist(path)
                    .map_err(|err| err.error)
                    .with_context(|| format!("while publishing {}", path.display()))?;

                Ok(())
            }
            Err(err) => {
                Err(err.error).with_context(|| format!("while persisting {}", path.display()))
            }
        }
    }

    pub fn set_downloads_folder_path(&mut self, path: PathBuf) -> Result<()> {
        fs::create_dir_all(&path)
            .with_context(|| "while trying to ensure chapter storage exists")?;

        let previous_parent = self
            .downloads_folder()
            .parent()
            .map(std::path::Path::to_path_buf);

        if self.downloads_folder() == path {
            return Ok(());
        }

        // Prepare the new location before publishing the path. A remount that
        // fails here must leave the storage exactly as it was, including the RAM
        // flags, so callers can treat an error as "nothing changed".
        self.remount_tmpfs_if_moved(previous_parent, &path)?;

        *self
            .downloads_folder_path
            .write()
            .unwrap_or_else(|poisoned| poisoned.into_inner()) = path;

        // Update the shared counter in place: replacing the Arc would leave
        // running jobs counting into an orphaned one.
        self.refresh_storage_size();

        Ok(())
    }

    /// Remounts RAM storage when the downloads folder moved to a new parent.
    ///
    /// tmpfs is mounted beside the downloads folder, so a change of parent
    /// leaves the existing mount behind. Split out so the non-Linux build does
    /// not have to cfg out half of an expression.
    #[cfg(target_os = "linux")]
    fn remount_tmpfs_if_moved(
        &mut self,
        previous_parent: Option<PathBuf>,
        requested_path: &Path,
    ) -> Result<()> {
        if !self.ram_enabled {
            return Ok(());
        }
        let Some(size_mb) = self.ram_size_mb else {
            return Ok(());
        };

        let requested_parent = requested_path.parent().map(std::path::Path::to_path_buf);
        if previous_parent == requested_parent {
            return Ok(());
        }

        let new_ram_path = Path::new(requested_path)
            .parent()
            .unwrap_or(Path::new(requested_path))
            .join("tmpfs");

        // Unmount the location being abandoned *before* mounting the new one, so
        // a failure here leaves a single live mount rather than two. `disable_ram`
        // resolves from the current path, which still points at the old mount.
        self.disable_ram();

        self.mount_ram_at(&new_ram_path, size_mb)
    }

    /// RAM storage is Linux-only, so there is nothing to remount elsewhere.
    #[cfg(not(target_os = "linux"))]
    fn remount_tmpfs_if_moved(
        &mut self,
        _previous_parent: Option<PathBuf>,
        _requested_path: &Path,
    ) -> Result<()> {
        Ok(())
    }

    // cache this function
    fn calculate_storage_size(&self) -> Size {
        let size_in_bytes: u64 = self
            .chapter_files_iterator()
            .filter_map(|entry| entry.metadata().ok().map(|metadata| metadata.len()))
            .sum();

        Size::from_bytes(size_in_bytes)
    }

    fn cached_storage_size(&self) -> Size {
        Size::from_bytes(self.cached_storage_size.load(Ordering::Relaxed))
    }

    /// Total size in bytes of persistently stored chapters, read from the
    /// in-memory counter maintained at startup and updated on every
    /// persist/delete. Performs no filesystem I/O.
    pub fn stored_size_bytes(&self) -> u64 {
        self.cached_storage_size.load(Ordering::Relaxed)
    }

    fn refresh_storage_size(&self) {
        self.cached_storage_size.store(
            self.calculate_storage_size().bytes() as u64,
            Ordering::Relaxed,
        );
    }

    async fn evict_least_recently_modified_chapter(&self) -> Result<u64> {
        let chapter_to_evict = self
            .find_least_recently_modified_chapter()?
            .ok_or_else(|| anyhow!("couldn't find any chapters to evict from storage"))?;

        debug!(
            "evict_least_recently_modified_chapter: evicting {}",
            chapter_to_evict.display()
        );

        let evicted_bytes = std::fs::metadata(&chapter_to_evict)
            .map(|m| m.len())
            .unwrap_or(0);

        match tokio::fs::remove_file(&chapter_to_evict).await {
            Ok(_) => {
                let _ = tokio::fs::remove_dir_all(sdr_path(&chapter_to_evict)).await;
            }
            Err(e) if e.kind() == std::io::ErrorKind::NotFound => {}
            Err(e) => {
                return Err(e).with_context(|| {
                    format!("Failed to delete file {}", chapter_to_evict.display())
                });
            }
        }

        Ok(evicted_bytes)
    }

    fn find_least_recently_modified_chapter(&self) -> Result<Option<PathBuf>> {
        let chapter_path = self
            .chapter_files_iterator()
            .filter_map(|entry| {
                let path = entry.path().to_owned();
                let modified = entry.metadata().ok()?.modified().ok()?;

                Some((path, modified))
            })
            .min_by_key(|(_, modified)| *modified)
            .map(|(path, _)| path);

        Ok(chapter_path)
    }

    fn chapter_files_iterator(&self) -> impl Iterator<Item = DirEntry> {
        WalkDir::new(self.downloads_folder().as_path())
            .into_iter()
            .filter_map(|entry| {
                let entry = entry.ok()?;
                let extension = entry.path().extension()?;
                let metadata = entry.metadata().ok()?;

                if !metadata.is_file() || !matches!(extension.to_str(), Some(ext) if CHAPTER_FILE_EXTENSION.contains(&ext))
                {
                    return None;
                }

                Some(entry)

            })
    }

    // DEPRECATED: This function provides backwards compatibility for the old chapter path format.
    // We should remove it after some versions (enough time for users to have already migrated :eyes:)
    fn path_for_chapter_legacy(&self, chapter_id: &ChapterId, is_novel: bool) -> PathBuf {
        let output_filename = sanitize_filename::sanitize(format!(
            "{}-{}.{}",
            chapter_id.source_id().value(),
            chapter_id.value(),
            if is_novel { "epub" } else { "cbz" }
        ));

        self.downloads_folder().join(output_filename)
    }

    fn path_for_chapter(&self, chapter_id: &ChapterId, is_novel: bool, use_ram: bool) -> PathBuf {
        let mut hasher = Sha256::new();
        hasher.update(chapter_id.source_id().value().as_bytes());
        hasher.update(chapter_id.manga_id().value().as_bytes());
        hasher.update(chapter_id.value().as_bytes());
        let hash_result = hasher.finalize();

        // Use URL-safe base64 encoding without padding for the filename
        let encoded_hash = general_purpose::URL_SAFE_NO_PAD.encode(hash_result);

        let output_filename = format!("{}.{}", encoded_hash, if is_novel { "epub" } else { "cbz" });

        if use_ram && self.ram_enabled {
            self.tmpfs_path().join(output_filename)
        } else {
            self.downloads_folder().join(output_filename)
        }
    }
}

fn sdr_path(file_path: &std::path::Path) -> std::path::PathBuf {
    let parent = file_path
        .parent()
        .unwrap_or_else(|| std::path::Path::new(""));
    let stem = file_path.file_stem().unwrap_or_default();
    parent.join(format!("{}.sdr", stem.to_string_lossy()))
}

/// Whether `name` has the shape `tempfile` gives to its default temporary
/// files: `.tmp` followed by exactly six ASCII alphanumeric characters.
fn is_tempfile_generated_name(name: &str) -> bool {
    name.strip_prefix(".tmp").is_some_and(|suffix| {
        suffix.len() == 6 && suffix.bytes().all(|b| b.is_ascii_alphanumeric())
    })
}

fn tmpfs_sibling(downloads_folder_path: &Path) -> Option<PathBuf> {
    downloads_folder_path
        .parent()
        .map(|parent| parent.join("tmpfs"))
        .filter(|path| path.is_dir())
}

#[cfg(test)]
mod tests {
    use super::*;
    use size::Size;
    use std::io::Write as _;
    use tempfile::tempdir;

    #[test]
    fn orphan_sweep_removes_only_tempfile_generated_regular_files() {
        let dir = tempdir().unwrap();
        let orphan = dir.path().join(".tmpAb3dE9");
        let backup_file = dir.path().join(".tmp-backup.cbz");
        let backup_dir = dir.path().join(".tmp-backup");
        let short_prefix = dir.path().join(".tmp");
        let chapter = dir.path().join("Zm9vYmFy.cbz");
        let generated_looking_dir = dir.path().join(".tmpZz9Yx0");

        fs::write(&orphan, b"partial").unwrap();
        fs::write(&backup_file, b"keep").unwrap();
        fs::create_dir(&backup_dir).unwrap();
        fs::write(&short_prefix, b"keep").unwrap();
        fs::write(&chapter, b"keep").unwrap();
        fs::create_dir(&generated_looking_dir).unwrap();

        ChapterStorage::cleanup_orphan_temp_files(dir.path()).unwrap();

        assert!(
            !orphan.exists(),
            "orphan temporary download should be removed"
        );
        assert!(backup_file.exists(), "non-generated names must be kept");
        assert!(backup_dir.exists(), "directories must be kept");
        assert!(short_prefix.exists(), "bare prefix must be kept");
        assert!(chapter.exists(), "persisted chapters must be kept");
        assert!(
            generated_looking_dir.exists(),
            "directories must be kept even when the name matches"
        );
    }

    #[test]
    fn poster_temp_files_are_swept_on_startup() {
        let dir = tempdir().unwrap();
        let poster_dir = dir.path().join(".posters");
        fs::create_dir_all(&poster_dir).unwrap();
        let orphan = poster_dir.join(".tmpAb3dE9");
        fs::write(&orphan, b"partial").unwrap();

        let _storage = ChapterStorage::new(dir.keep(), Size::from_mebibytes(100.0), false).unwrap();

        assert!(!orphan.exists());
    }

    fn make_storage() -> ChapterStorage {
        let dir = tempdir().unwrap();
        ChapterStorage::new(dir.keep(), Size::from_mebibytes(100.0), false).unwrap()
    }

    fn make_rgb_jpeg(width: u32, height: u32) -> Vec<u8> {
        let pixels: Vec<u8> = vec![128u8; (width * height * 3) as usize];
        let mut comp = mozjpeg::Compress::new(mozjpeg::ColorSpace::JCS_RGB);
        comp.set_size(width as usize, height as usize);
        comp.set_fastest_defaults();
        let mut comp = comp.start_compress(Vec::new()).unwrap();
        comp.write_scanlines(&pixels).unwrap();
        comp.finish().unwrap()
    }

    fn output_dimensions(jpeg: &[u8]) -> (u32, u32) {
        let cursor = std::io::Cursor::new(jpeg);
        let img = image::ImageReader::new(cursor)
            .with_guessed_format()
            .unwrap()
            .decode()
            .unwrap();
        (img.width(), img.height())
    }

    #[test]
    fn clones_share_an_updated_size_limit() {
        let dir = tempdir().unwrap();
        let storage =
            ChapterStorage::new(dir.path().to_path_buf(), Size::from_mebibytes(100.0), false)
                .unwrap();
        let clone = storage.clone();
        storage.set_storage_size_limit(Size::from_mebibytes(2.0));
        assert_eq!(
            clone.size_limit().bytes(),
            Size::from_mebibytes(2.0).bytes()
        );
    }

    #[tokio::test]
    async fn deleting_an_errors_file_leaves_the_size_counter_alone() {
        let dir = tempdir().unwrap();
        let storage =
            ChapterStorage::new(dir.path().to_path_buf(), Size::from_mebibytes(100.0), false)
                .unwrap();
        let chapter_id = ChapterId::from_strings(
            "source".to_string(),
            "manga".to_string(),
            "chapter".to_string(),
        );
        let staging = tempdir().unwrap();
        let temporary_file = NamedTempFile::new_in(staging.path()).unwrap();
        fs::write(temporary_file.path(), b"chapter bytes").unwrap();
        let persisted = storage
            .persist_chapter(&chapter_id, false, temporary_file, &vec![], false)
            .await
            .unwrap();
        let stored = storage.stored_size_bytes();
        let errors = storage.errors_source_path(&persisted).unwrap();
        fs::write(&errors, b"{}").unwrap();
        storage
            .delete_filename(
                errors.file_name().unwrap().to_string_lossy().into_owned(),
                false,
            )
            .await
            .unwrap();
        assert_eq!(storage.stored_size_bytes(), stored);
    }

    #[tokio::test]
    async fn a_job_cloned_before_a_path_change_persists_into_the_new_path() {
        let first = tempdir().unwrap();
        let second = tempdir().unwrap();
        let storage = ChapterStorage::new(
            first.path().to_path_buf(),
            Size::from_mebibytes(100.0),
            false,
        )
        .unwrap();

        // A download job takes a copy when it is created, then the user moves
        // the storage folder while the download is still running.
        let job_storage = storage.clone();
        let chapter_id = ChapterId::from_strings(
            "source".to_string(),
            "manga".to_string(),
            "chapter".to_string(),
        );

        let staging = tempdir().unwrap();
        let temporary_file = NamedTempFile::new_in(staging.path()).unwrap();
        fs::write(temporary_file.path(), b"chapter bytes").unwrap();

        let mut shared = storage;
        shared
            .set_downloads_folder_path(second.path().to_path_buf())
            .unwrap();

        let persisted = job_storage
            .persist_chapter(&chapter_id, false, temporary_file, &vec![], false)
            .await
            .unwrap();

        assert!(
            persisted.starts_with(second.path()),
            "a copy that outlives the change must persist into the new path, got {}",
            persisted.display()
        );
    }

    #[test]
    fn image_is_transcoded_to_jpeg() {
        let _storage = make_storage();
        let input = make_rgb_jpeg(200, 300);
        let output = ChapterStorage::convert_image_data_to_jpeg(&input).unwrap();
        let (w, h) = output_dimensions(&output);
        assert_eq!((w, h), (200, 300));
    }

    #[test]
    fn tall_poster_is_capped_to_thumbnail_height() {
        let input = make_rgb_jpeg(400, 1200);
        let output = ChapterStorage::convert_image_data_to_jpeg(&input).unwrap();
        let (w, h) = output_dimensions(&output);
        assert_eq!((w, h), (171, 512));
    }

    #[tokio::test]
    async fn poster_index_finds_written_poster_by_id() {
        let storage = make_storage();
        let manga_id = MangaId::from_strings("source".into(), "manga".into());
        let path = storage.path_for_poster(&manga_id);
        fs::create_dir_all(path.parent().unwrap()).unwrap();
        fs::write(&path, b"poster").unwrap();

        let index = storage.poster_index().await;
        assert_eq!(index.path_for(&manga_id), Some(path));
        assert_eq!(
            index.path_for(&MangaId::from_strings("source".into(), "other".into())),
            None
        );
    }

    #[tokio::test]
    async fn poster_keeps_legacy_file_name_and_directory() {
        let storage = make_storage();
        let manga_id = MangaId::from_strings("source".into(), "manga".into());
        let path = storage.path_for_poster(&manga_id);
        assert_eq!(path.parent().unwrap().file_name().unwrap(), ".posters");
        assert!(!path.exists());
    }

    /// The cross-device fallback is the only branch that reads the staged file,
    /// so it has to cope with a cursor the writer left at the end.
    #[test]
    fn persist_into_copies_the_whole_file_across_filesystems() {
        // The rename only crosses a device when the two live on different
        // filesystems; skip where that is not available.
        let Some(staging) = tempdir_in_different_device() else {
            return;
        };
        let destination_dir = tempdir().unwrap();
        if stat_device(staging.path()) == stat_device(destination_dir.path()) {
            return;
        }

        let contents = b"chapter bytes that must arrive intact";
        let temporary_file = NamedTempFile::new_in(staging.path()).unwrap();
        {
            let mut writer = temporary_file.as_file();
            writer.write_all(contents).unwrap();
            // Leave the cursor at the end, as the CBZ writer does.
            writer.seek(std::io::SeekFrom::End(0)).unwrap();
        }

        let destination = destination_dir.path().join("chapter.cbz");
        ChapterStorage::persist_into(temporary_file, &destination).unwrap();

        assert_eq!(fs::read(&destination).unwrap(), contents);
    }

    fn tempdir_in_different_device() -> Option<tempfile::TempDir> {
        tempfile::Builder::new()
            .prefix("rakuyomi-crossdev")
            .tempdir_in("/dev/shm")
            .ok()
    }

    fn stat_device(path: &Path) -> u64 {
        use std::os::unix::fs::MetadataExt;
        fs::metadata(path).unwrap().dev()
    }

    #[tokio::test]
    async fn a_path_change_keeps_the_job_counter_shared() {
        let first = tempdir().unwrap();
        let second = tempdir().unwrap();
        let storage = ChapterStorage::new(
            first.path().to_path_buf(),
            Size::from_mebibytes(100.0),
            false,
        )
        .unwrap();

        let job_storage = storage.clone();
        let mut shared = storage;
        shared
            .set_downloads_folder_path(second.path().to_path_buf())
            .unwrap();

        let chapter_id = ChapterId::from_strings("source".into(), "manga".into(), "chapter".into());
        let staging = tempdir().unwrap();
        let temporary_file = NamedTempFile::new_in(staging.path()).unwrap();
        fs::write(temporary_file.path(), b"12345").unwrap();

        job_storage
            .persist_chapter(&chapter_id, false, temporary_file, &vec![], false)
            .await
            .unwrap();

        assert_eq!(
            shared.stored_size_bytes(),
            5,
            "a job cloned before the change must still update the shared counter"
        );
    }

    /// Disabling RAM must be sticky: a later storage-path change ran the
    /// remount whenever a size was still remembered, silently turning RAM back
    /// on behind the user's back.
    #[test]
    fn changing_the_path_does_not_re_enable_disabled_ram() {
        let first = tempdir().unwrap();
        let second = tempdir().unwrap();
        // Use a nested folder so the tmpfs sibling stays inside each tempdir:
        // `tmpfs_path` is the parent of the downloads folder, and pointing it at
        // the tempdir root would put the mount point in the system temp folder
        // where `disable_ram` could remove an unrelated directory.
        let mut storage = ChapterStorage::new(
            first.path().join("downloads"),
            Size::from_mebibytes(100.0),
            false,
        )
        .unwrap();

        // RAM was on once and the user turned it off; the remembered size is
        // what a later path change must not act on.
        storage.ram_enabled = true;
        storage.ram_size_mb = Some(64);
        storage.disable_ram();
        assert!(!storage.is_ram_enabled());

        storage
            .set_downloads_folder_path(second.path().join("downloads"))
            .unwrap();

        assert!(
            !storage.is_ram_enabled(),
            "a path change must not re-enable RAM storage"
        );
    }

    /// A remount that cannot complete must not publish the new path: callers
    /// treat an error here as "nothing changed".
    ///
    /// Linux only: elsewhere `remount_tmpfs_if_moved` is a no-op, so no error is
    /// raised and there is nothing to assert.
    #[cfg(target_os = "linux")]
    #[test]
    fn a_failed_remount_leaves_the_downloads_path_untouched() {
        let first = tempdir().unwrap();
        let second = tempdir().unwrap();
        let mut storage = ChapterStorage::new(
            first.path().to_path_buf(),
            Size::from_mebibytes(100.0),
            false,
        )
        .unwrap();

        // Pretend RAM storage is on, and make its mount point impossible to
        // create by occupying the name with a regular file.
        storage.ram_enabled = true;
        storage.ram_size_mb = Some(64);
        fs::write(second.path().join("tmpfs"), b"not a directory").unwrap();

        let before = storage.downloads_path();
        let result = storage.set_downloads_folder_path(second.path().join("downloads"));

        assert!(result.is_err(), "the remount must fail here");
        assert_eq!(
            storage.downloads_path(),
            before,
            "a failed remount must not move the storage path"
        );
        // The path must be left alone; that is the contract callers rely on. RAM
        // is dropped on the way - `remount_tmpfs_if_moved` unmounts the location
        // it is leaving before mounting the new one, so a failure part-way
        // through leaves the storage without RAM rather than on a half-moved
        // path. Losing RAM is recoverable; an unsaved directory is not.
        assert!(
            !storage.is_ram_enabled(),
            "a failed remount must leave RAM off rather than half-applied"
        );
    }

    /// A rollback must land on the persisted directory even when the RAM
    /// remount for it cannot succeed, otherwise chapters keep going somewhere
    /// the settings file does not name.
    #[test]
    fn restore_downloads_path_publishes_the_path_even_with_ram_enabled() {
        let first = tempdir().unwrap();
        let second = tempdir().unwrap();
        let mut storage = ChapterStorage::new(
            first.path().join("downloads"),
            Size::from_mebibytes(100.0),
            false,
        )
        .unwrap();

        // Move the storage to `second` by the only path that cannot fail: a real
        // mount needs CAP_SYS_ADMIN, which the test host may lack, and
        // `set_downloads_folder_path(...).ok()` would then leave the path
        // untouched and make the assertion below vacuous.
        storage.restore_downloads_path(second.path().join("downloads"));
        assert_eq!(
            storage.downloads_path(),
            second.path().join("downloads"),
            "the fixture must actually move the storage"
        );

        // Pretend RAM is on at that location.
        storage.ram_enabled = true;
        storage.ram_size_mb = Some(64);

        storage.restore_downloads_path(first.path().join("downloads"));

        assert_eq!(storage.downloads_path(), first.path().join("downloads"));
        assert!(
            !storage.is_ram_enabled(),
            "restoring without a remount must drop RAM rather than lie about it"
        );
    }

    /// A rollback must not leave a tmpfs mounted for the directory it abandons:
    /// `ram_enabled` is cleared, so no later call would ever unmount it.
    ///
    /// Linux only: elsewhere `disable_ram` only clears the flags and never
    /// touches the directory, so there is nothing to assert.
    #[cfg(target_os = "linux")]
    #[test]
    fn restore_downloads_path_unmounts_the_abandoned_location() {
        let first = tempdir().unwrap();
        let second = tempdir().unwrap();
        let mut storage = ChapterStorage::new(
            first.path().join("downloads"),
            Size::from_mebibytes(100.0),
            false,
        )
        .unwrap();

        // Simulate "the path was published to `second` and a tmpfs was mounted
        // there": a real mount needs CAP_SYS_ADMIN, which the test host may lack,
        // so put the runtime in that state directly and create the mount point.
        storage.restore_downloads_path(second.path().join("downloads"));
        let abandoned_mount = second.path().join("tmpfs");
        fs::create_dir_all(&abandoned_mount).unwrap();
        storage.ram_enabled = true;
        storage.ram_size_mb = Some(64);

        storage.restore_downloads_path(first.path().join("downloads"));

        assert_eq!(storage.downloads_path(), first.path().join("downloads"));
        assert!(
            !storage.is_ram_enabled(),
            "RAM must be off after a bare restore"
        );
        assert!(
            !abandoned_mount.exists(),
            "the abandoned mount point must not be left behind, got {}",
            abandoned_mount.display()
        );
    }
}
