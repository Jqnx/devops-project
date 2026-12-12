# backrest stack

Backrest on `backrest.vanlook.dev`: a web UI and scheduler around restic. It replaces the
earlier cron + shell scripts, because the whole point is a UI and one scheduler.

## What runs when

| Task | When | Where |
|---|---|---|
| backup | 03:00 UTC daily | plan `nightly` |
| forget (retention) | after every backup | 7 daily / 4 weekly / 6 monthly |
| prune | Sunday 05:00 UTC | repo `r2` |
| check (`--read-data-subset=10%`) | Sunday 04:00 UTC | repo `r2` |

## The pre-backup hook

Backrest ships restic, rclone and curl, but **no `pg_dump`**. A copied Postgres data
directory is not a backup, so the image adds `postgresql17-client` and the plan runs
`scripts/backrest-predump.sh` as a `CONDITION_SNAPSHOT_START` hook:

1. `pg_dumpall` of the Authentik cluster into `/staging/db/`
2. every `.env` under `/srv/devops` into `/staging/env/` (except this stack's own)
3. the plan then backs up `/staging` and the read-only volume mounts under `/volumes`

The hook is `ON_ERROR_FATAL`: if the dump fails, no snapshot is made and the error hook
fires. A backup without a fresh dump is worse than no backup.

## Notifications

`curl` to `https://ntfy.vanlook.dev/backups` with the `backup` user's token, not the
Shoutrrr integration: shoutrrr's ntfy service sends no `Authorization` header, so it
cannot use a token. One message on success, one with priority `high` on any error.

## Setup, once

```bash
cp .env.example .env          # R2 keys, restic password, DB password, ntfy token
chmod 600 .env
scripts/install-backrest.sh   # seeds config.json into the config volume
docker compose up -d
```

Then open the UI: it asks to create an admin account, and the repo needs one click on
**Initialize** the first time (Backrest creates the restic repo for you).

## Changing the plan later

The UI writes to `/config/config.json` inside the volume. To keep git honest:

```bash
docker cp backrest:/config/config.json stacks/backrest/config.json
```

Then commit. `config.json` holds no secrets: the repository URI and password use
`${VAR}` expansion, resolved from the environment.
