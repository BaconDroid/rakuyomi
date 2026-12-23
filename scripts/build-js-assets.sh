#!/usr/bin/env bash
# Rebuilds the embedded JS runtime bundles from TypeScript sources (requires
# bun):
#   - LNReader:    lnreader_js/ -> lnreader/assets/libs.js
#   - MangaYomi:   mangayomi/polyfill/ -> mangayomi/js_assets/polyfill.js
set -euo pipefail

# Resolve the script's own directory once: every `cd` below must be
# relative to it, because the working directory changes as we build.
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"

for spec in "lnreader/lnreader_js|libs.js|../assets/libs.js" "mangayomi/polyfill|polyfill.js|../js_assets/polyfill.js"; do
  IFS='|' read -r dir name output <<< "$spec"
  cd "$SCRIPT_DIR/../backend/shared/src/source/$dir"
  bun install --frozen-lockfile
  bun run build
  echo "$name rebuilt: $(wc -c < "$output") bytes"
done
