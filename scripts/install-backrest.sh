#!/usr/bin/env bash
# Seed the Backrest config into its volume, once, before the first start.
# Idempotent: it overwrites the config, so re-run it after editing config.json in git.
set -euo pipefail

REPO_DIR="${REPO_DIR:-/srv/devops}"
VOLUME="${VOLUME:-backrest_config}"
SRC="$REPO_DIR/stacks/backrest/config.json"

[ -f "$SRC" ] || { echo "missing $SRC" >&2; exit 1; }

docker run --rm -v "${VOLUME}:/config" -v "$SRC:/seed.json:ro" alpine \
  sh -c 'cp /seed.json /config/config.json && chmod 600 /config/config.json'
echo "seeded ${VOLUME}:/config/config.json from ${SRC}"
echo "restart the container to load it: docker compose -f $REPO_DIR/stacks/backrest/compose.yml up -d"
