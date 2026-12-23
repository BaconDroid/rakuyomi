#!/usr/bin/env bash

set -e

TARGET=$1 BUILD_NAME=$2 TYPE_BUILD=$3

OUT="build/${BUILD_NAME}"
mkdir -p "$OUT"

cp -r frontend/rakuyomi.koplugin/* "$OUT/"
find "$OUT" \( -name '*_spec.lua' -o -name 'spec_helper.lua' \) -delete

( cd "$OUT/l10n"; make mo; rm -rf templates ./*/*.po .gitignore ./*.sh Makefile ./*.md ./*.po )

if [ "$TARGET" != "none" ]; then
    cp backend/target/$TARGET/release/cbz_metadata_reader "$OUT/"
    cp backend/target/$TARGET/release/server "$OUT/"
fi

VERSION="${SEMANTIC_RELEASE_VERSION:-1.0.0}"
echo "{ \"version\": \"$VERSION\", \"build\": \"$TYPE_BUILD\" }" \
    > "$OUT/BUILD_INFO.json"

echo "DONE → $OUT (version=$VERSION)"
