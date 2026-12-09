#!/usr/bin/env bash
# Weekly `restic check` with a slice of real data. Catches repository damage before a
# restore does.
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SUBSET="${SUBSET:-10%}"

notify() {
  [ -n "${NTFY_PUBLISH_TOKEN:-}" ] || return 0
  NTFY_URL="${NTFY_URL:-https://ntfy.vanlook.dev}" "$HERE/notify.sh" backups "$1" "${2:-default}" || true
}

if ! restic check --read-data-subset="${SUBSET}"; then
  notify "restic check FAILED on $(hostname)" high
  exit 1
fi
