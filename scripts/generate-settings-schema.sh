#!/usr/bin/env bash
set -e

if ! command -v cargo &> /dev/null; then
    echo " Error: cargo not found. Install Rust before running this script."
    exit 1
fi

BACKEND_DIR="./backend"
OUTPUT_DIR="./build"

if [ ! -d "$BACKEND_DIR" ]; then
    echo " Error: '$BACKEND_DIR' directory not found."
    echo "Please ensure you are running this script from the root folder of the project."
    exit 1
fi

export RUST_FONTCONFIG_DLOPEN="on"
export FONTCONFIG_NO_PKG_CONFIG="1"
export FREETYPE_NO_PKG_CONFIG="1"
export RUST_FREETYPE_DLOPEN="on"
export FREETYPE_DLOPEN="1"

cargo build --package shared --release --manifest-path "$BACKEND_DIR/Cargo.toml"

SCHEMA_SOURCE="$BACKEND_DIR/target/release/settings.schema.json"

if [ ! -f "$SCHEMA_SOURCE" ]; then
    echo " Error: Build completed but '$SCHEMA_SOURCE' was not found."
    exit 1
fi

mkdir -p "$OUTPUT_DIR"
cp "$SCHEMA_SOURCE" "$OUTPUT_DIR/settings.schema.json"
echo " Schema file generated at: $OUTPUT_DIR/settings.schema.json"
