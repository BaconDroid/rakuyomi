# RakuYomi — AI Agent Guide

## Project Overview

Manga reader plugin for KOReader. Rust HTTP server + Lua plugin frontend.
Rust backend handles sources (WASM/JS), downloads, DB (SQLite); Lua plugin provides UI within KOReader.

Architecture: `Backend.lua` (Lua) → HTTP/JSON → `server` (axum, Rust) → SQLite + WASM sources.

## Repository Structure

- `backend/` — Rust workspace
  - `server/` — HTTP server (binary + cdylib for Android JNI)
  - `shared/` — core domain: manga models, DB (sqlx/SQLite), source manager (wasmi), downloader, settings
  - `cbz_metadata_reader/` — CBZ metadata extraction binary
  - `wasm_macros/` — proc-macro crate for WASM bindings
  - `wasm_shared/` — shared WASM interop types
- `frontend/rakuyomi.koplugin/` — Lua plugin (KOReader)
  - `Backend.lua` — central API, server communication
  - `Platform.lua` — platform dispatch (android vs generic_unix)
  - `platform/` — platform implementations (TCP vs UDS + fork/exec)
  - `main.lua` — plugin entry, registers menu & Dispatcher
  - `LibraryView.lua`, `ChapterListing.lua`, `MangaSearchResults.lua` etc. — UI views
  - `jobs/` — async download jobs
  - `l10n/` — translations (40+ languages)
- `docs/` — mdBook documentation
- `scripts/` — build scripts

## Rust Conventions

- Edition 2021, toolchain stable
- snake_case functions/vars, CamelCase types
- `anyhow::Result` in binaries, `thiserror` for library error enums
- axum with `FromRef` state pattern
- tokio multi-threaded async throughout
- JNI code in `server/src/jni.rs` behind `#[cfg(target_os = "android")]`
- Release profile: `opt-level=3`, `lto="fat"`, `codegen-units=1`, `panic="abort"`
- Cross-compile targets: `x86_64-unknown-linux-musl`, `aarch64-unknown-linux-musl`, `arm-unknown-linux-musleabi[hf]`, `aarch64-linux-android` etc.

## Lua Conventions

- LuaJIT 5.1 compatibility (KOReader uses LuaJIT)
- Require-based modules returning tables
- CamelCase for module names/classes, snake_case for locals/functions
- EmmyLua annotations on all public APIs (`--- @class`, `--- @param`, `--- @return`)
- KOReader widget pattern: `local Foo = InputContainer:extend { ... }`
- UI via `UIManager:show()`, frame containers, etc.

## Build

```sh
scripts/build-all.sh <target>   # cross-compile + package plugin
```

CI (root): `.github/workflows/build.yml` - 5 Linux targets via `cross` + Podman
(`desktop`, `aarch64`, `kindle`, `kindlehf`, `kindlea9`) plus three Android ABI
jobs (`armv7` API 18, `aarch64`/`x86_64` API 21) that build the JNI shared
library with `scripts/build-rust-android.sh` and upload it; CI sets
`RAKUYOMI_ANDROID_JNILIBS_DIR=build/android-jni`, while the script defaults to
the sibling `rakuyomi_bridge` checkout for local bridge builds. macOS is
disabled by policy (matching `yuuki-kagura`): GitHub macOS runners crash/fail
frequently, so CI builds Linux and Android only.
Versioning: `semantic-release` from commit messages. A `feat` merge on `main`
releases one version (including pending fixes); `fix`-only merges wait, and a
manual `workflow_dispatch` of Build on `main` can release a batch of fixes.

## Platform Architecture

- **Unix** (Kindle, Kobo, etc.): fork/exec `server` binary, UDS (`/tmp/rakuyomi.sock`); the Lua plugin talks to it directly over FFI sockets
- **Android**: `Rakuyomi Bridge` companion app (`yuuki-kagura/rakuyomi_bridge`) loads `librakuyomi_server.so` via JNI and serves the Rust server on TCP `127.0.0.1:8787`

Data directory: `<KOReader data dir>/rakuyomi/` (`Paths.getHomeDirectory()`).

## Open follow-ups
- Upstreaming the reading-status feature: #42 was closed NOT_PLANNED pointing here.
- Five `zip` advisories are accepted rather than fixed: see `SECURITY-dependencies.md`.

## Key Rules

- No emojis in code or comments
- KDoc/Javadoc for all Rust public APIs, EmmyLua for Lua
- Keep Rust backend + Lua frontend loosely coupled via JSON API

## Update translation texts

```sh
cd frontend/rakuyomi.koplugin/l10n
make update-trans
```
