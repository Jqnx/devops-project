#!/usr/bin/env bash
# Publish a notification to ntfy. The token comes from the environment, never from git.
#
#   NTFY_PUBLISH_TOKEN=tk_... ./scripts/notify.sh backups "restic finished: 2.1 GiB"
#
# Exit code is the HTTP status check: a failing notification should fail the job that
# depends on it, otherwise you only notice the silence weeks later.
set -euo pipefail

topic="${1:?usage: notify.sh <topic> <message> [priority]}"
message="${2:?usage: notify.sh <topic> <message> [priority]}"
priority="${3:-default}"
base="${NTFY_URL:-https://ntfy.vanlook.dev}"

: "${NTFY_PUBLISH_TOKEN:?NTFY_PUBLISH_TOKEN is not set}"

code=$(curl -sS -o /dev/null -w '%{http_code}' \
  -H "Authorization: Bearer ${NTFY_PUBLISH_TOKEN}" \
  -H "Priority: ${priority}" \
  -H "Title: ${topic}" \
  -d "${message}" \
  "${base}/${topic}")

if [ "${code}" != "200" ]; then
  echo "notify: ntfy returned ${code}" >&2
  exit 1
fi
