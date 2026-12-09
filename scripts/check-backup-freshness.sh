#!/usr/bin/env bash
# Alert when the newest snapshot is older than MAX_HOURS.
# This is the watchdog for the case where backup.sh silently stopped running.
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
MAX_HOURS="${MAX_HOURS:-36}"

notify() {
  [ -n "${NTFY_PUBLISH_TOKEN:-}" ] || return 0
  NTFY_URL="${NTFY_URL:-https://ntfy.vanlook.dev}" "$HERE/notify.sh" backups "$1" "${2:-default}" || true
}

latest=$(restic snapshots --latest 1 --json 2>/dev/null | grep -o '"time":"[^"]*"' | head -1 | cut -d'"' -f4 || true)
if [ -z "${latest}" ]; then
  echo "no snapshots in the repository at all"
  notify "no snapshots in the repository at all" high
  exit 1
fi

age_h=$(( ( $(date -u +%s) - $(date -u -d "${latest}" +%s) ) / 3600 ))
echo "newest snapshot: ${latest} (${age_h}h old, limit ${MAX_HOURS}h)"

if [ "${age_h}" -gt "${MAX_HOURS}" ]; then
  notify "newest backup is ${age_h}h old, limit ${MAX_HOURS}h" high
  exit 1
fi
