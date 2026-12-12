#!/usr/bin/env bash
# Pre-backup hook, run inside the Backrest container.
# Dumps the database and copies the .env files into /staging, which the plan backs up.
set -euo pipefail

STAGING=/staging
APP_DIR=/app

# /staging is a mount point: clear its contents, never the directory itself.
find "$STAGING" -mindepth 1 -maxdepth 1 -exec rm -rf {} +
mkdir -p "$STAGING/db" "$STAGING/env"

echo "== pg_dumpall from ${PGHOST}"
pg_dumpall --clean --if-exists -h "$PGHOST" -U "$PGUSER" > "$STAGING/db/authentik.sql"
[ -s "$STAGING/db/authentik.sql" ] || { echo "dump came out empty"; exit 1; }

# .env files are secrets, but a rebuild without them is a rebuild from scratch.
# stacks/backrest/.env is skipped: it holds the keys to this repository.
echo "== .env files"
cd "$APP_DIR"
find . -maxdepth 3 -name .env -not -path './stacks/backrest/.env' | while IFS= read -r f; do
  mkdir -p "$STAGING/env/$(dirname "$f")"
  cp "$f" "$STAGING/env/$f"
done

echo "staged: $(du -sh "$STAGING" | cut -f1)"
