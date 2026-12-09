#!/usr/bin/env bash
# Install the cron entries and their log rotation. Run once as root after a deploy.
set -euo pipefail

REPO_DIR="${REPO_DIR:-/srv/devops}"

install -m 644 -o root -g root "$REPO_DIR/deploy/cron.d/restic-backup" /etc/cron.d/restic-backup
install -m 644 -o root -g root "$REPO_DIR/deploy/logrotate/restic-backup" /etc/logrotate.d/restic-backup

if [ ! -f "$REPO_DIR/scripts/backup.env" ]; then
  echo "warning: $REPO_DIR/scripts/backup.env is missing -- the cron jobs will fail until you create it from backup.env.example" >&2
fi

echo "installed. schedule:"
grep -vE '^[[:space:]]*(#|$)' /etc/cron.d/restic-backup | grep -vE '^(SHELL|PATH)=' | sed 's/^/  /'
