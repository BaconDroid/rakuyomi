//! Live regression test for issue #304 ("could not read data from page
//! descriptor").
//!
//! The published source indexes ship SDK-next modules (their wasm imports
//! `std.buffer_len`/`std.read_buffer`), but their `source.json` carries no
//! `min_app_version`, so they used to be misdetected as legacy SDK: the boot
//! fallback instantiated them with the next-SDK imports while `next_sdk`
//! stayed false, driving the host store through the legacy code paths until
//! every call failed with "could not read data from page descriptor". This
//! test installs sources from the published aidoku-community index and
//! asserts a search returns results.
//!
//! Network-dependent: gated behind `#[ignore]` so CI stays offline; run with:
//!
//! ```sh
//! cargo test -p shared --test aidoku_issue304 -- --ignored --nocapture
//! ```

mod common;

use shared::{settings::Settings, source_manager::SourceManager};
use tokio_util::sync::CancellationToken;

const INDEXES: [&str; 1] = ["https://aidoku-community.github.io/sources/index.min.json"];

async fn search_smoke(id: &str) {
    let dir = std::env::temp_dir().join(format!("rakuyomi-issue304-{id}"));
    // Start clean so a previous run cannot leak a persisted `.source`
    // sidecar and mask the missing-`min_app_version` detection path.
    if dir.exists() {
        std::fs::remove_dir_all(&dir).unwrap();
    }
    std::fs::create_dir_all(&dir).unwrap();
    let file = common::download_aidoku_aix(INDEXES[0], id, &dir).await;
    let mut manager = SourceManager::from_folder(dir, Settings::default()).unwrap();
    let source = common::install_aidoku_source(&mut manager, id, &file, "aidoku-issue304");

    let token = CancellationToken::new();
    let result = tokio::task::spawn_blocking(move || {
        let mut backend = common::aidoku_backend(&source);
        let result = backend.search_mangas(token, "one piece".to_string(), 1);
        // The module boots on the first call; an SDK-next module must have
        // been driven with the next-SDK host paths (issue #304).
        assert!(backend.next_sdk, "SDK-next module must boot as next SDK");
        result
    })
    .await
    .unwrap();

    match result {
        Ok((mangas, has_next)) => {
            assert!(!mangas.is_empty(), "expected search results");
            println!("{id}: {} results, has_next={has_next}", mangas.len());
        }
        Err(e) => {
            // A source-side failure (its own request/module errors) is not a
            // regression; the issue-#304 host bug had a specific signature.
            let text = format!("{e:#}");
            for signature in [
                "could not read data from page descriptor",
                "Can't serialize Object",
                "could not find exported function",
            ] {
                assert!(
                    !text.contains(signature),
                    "issue-304 signature still present: {text}"
                );
            }
            println!("{id}: source-side failure (not a #304 regression): {text}");
        }
    }
}

#[tokio::test]
#[ignore = "live network test; run with --ignored"]
async fn mangadex_search_issue304() {
    search_smoke("multi.mangadex").await;
}

#[tokio::test]
#[ignore = "live network test; run with --ignored"]
async fn weebcentral_search_issue304() {
    search_smoke("en.weebcentral").await;
}

#[tokio::test]
#[ignore = "live network test; run with --ignored"]
async fn ezmanga_search_issue304() {
    // From the aidoku-community index: the index the reporter of #304
    // actually had configured in settings.json.
    search_smoke("en.ezmanga").await;
}
