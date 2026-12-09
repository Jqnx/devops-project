#!/usr/bin/env bash
# Nightly restic backup of the stack. Runs as root from backup.timer.
# Order matters: dump the database, copy the volumes, then let restic read the result.
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
STAGING="${STAGING:-/srv/devops/backup-staging}"
APP_DIR="${APP_DIR:-/srv/devops}"
PG_CONTAINER="${PG_CONTAINER:-authentik-postgresql}"
PG_USER="${PG_USER:-authentik}"
# /run needs root; override when running the script as a normal user.
LOCK_FILE="${LOCK_FILE:-/run/restic-backup.lock}"
# Docker's data-root moves on hosts with a separate disk; also makes the script
# testable without root.
DOCKER_VOLUMES_DIR="${DOCKER_VOLUMES_DIR:-/var/lib/docker/volumes}"

# Deliberately NOT backed up:
#   authentik_pgdata  a copied data directory is not a backup; it is dumped below
#   ntfy_ntfy-lib     users, ACLs and tokens are regenerated from server.yml + .env
#   ntfy_ntfy-cache   message cache
#   gatus_gatus-data  monitoring history, nothing to restore
VOLUMES=(authentik_certs authentik_media traefik_acme)

notify() {
  local msg="$1" prio="${2:-default}"
  [ -n "${NTFY_PUBLISH_TOKEN:-}" ] || return 0
  NTFY_URL="${NTFY_URL:-https://ntfy.vanlook.dev}" "$HERE/notify.sh" backups "$msg" "$prio" || true
}

on_error() {
  local code=$?
  notify "backup FAILED on $(hostname), exit ${code}" high
  exit "$code"
}
trap on_error ERR

# A hung run must not overlap the next timer tick.
exec 9>"$LOCK_FILE"
flock -n 9 || { echo "another backup is running, skipping"; exit 0; }

rm -rf "$STAGING"
mkdir -p "$STAGING/db" "$STAGING/volumes" "$STAGING/env"

echo "== postgres dump"
docker exec "$PG_CONTAINER" pg_dumpall --clean --if-exists -U "$PG_USER" > "$STAGING/db/authentik.sql"
[ -s "$STAGING/db/authentik.sql" ] || { echo "dump came out empty"; false; }

echo "== volumes"
for vol in "${VOLUMES[@]}"; do
  src="${DOCKER_VOLUMES_DIR}/${vol}/_data"
  # Fail loudly: a renamed volume must not become a silently empty backup.
  # Needs root: /var/lib/docker is mode 710 root:root.
  [ -d "$src" ] || { echo "volume ${vol} missing or unreadable under ${DOCKER_VOLUMES_DIR} (run as root)"; false; }
  mkdir -p "$STAGING/volumes/${vol}"
  cp -a "${src}/." "$STAGING/volumes/${vol}/"
done

# scripts/backup.env is deliberately not matched: it holds the keys to this
# repository, so it does not belong inside it.
echo "== env files"
while IFS= read -r f; do
  rel="${f#"$APP_DIR"/}"
  mkdir -p "$STAGING/env/$(dirname "$rel")"
  cp -a "$f" "$STAGING/env/$rel"
done < <(find "$APP_DIR" -maxdepth 3 -name .env -type f)

echo "== restic backup"
restic backup "$STAGING" --tag nightly --host "$(hostname)"

echo "== retention"
restic forget --keep-daily 7 --keep-weekly 4 --keep-monthly 6 --prune

rm -rf "$STAGING"
notify "backup ok on $(hostname)" low
