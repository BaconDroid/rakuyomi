#!/usr/bin/env bash
set -ev

export DATABASE_URL="sqlite:/tmp/rakuyomi.db"

cd "${DEVENV_ROOT}/backend/shared"

cargo sqlx db create
cargo sqlx migrate run
cargo sqlx prepare

echo "sqlx queries prepared successfully!"