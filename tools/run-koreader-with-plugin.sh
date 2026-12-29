#!/usr/bin/env bash

export RAKUYOMI_SERVER_COMMAND_OVERRIDE="cargo run --manifest-path backend/Cargo.toml -p server --"
if [[ "$1" == "--debug" ]]; then
    export RAKUYOMI_SERVER_COMMAND_OVERRIDE="cargo debugger --manifest-path backend/Cargo.toml -p server --"
fi

export RAKUYOMI_SERVER_WORKING_DIRECTORY="$PWD"
[ -z "${RAKUYOMI_SERVER_STARTUP_TIMEOUT+x}" ] && export RAKUYOMI_SERVER_STARTUP_TIMEOUT="600"

export RAKUYOMI_CBZ_METADATA_READER_COMMAND_OVERRIDE="cargo run --manifest-path backend/Cargo.toml -p cbz_metadata_reader --"
export RAKUYOMI_CBZ_METADATA_READER_WORKING_DIRECTORY="$PWD"

exec nix run .#rakuyomi.koreader-with-plugin -- "$HOME"
