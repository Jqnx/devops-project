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
directory is not a backup, so the image adds `postgresql17-client` and the plan runs one
inline command as a `CONDITION_SNAPSHOT_START` hook:

```
mkdir -p /staging/db && pg_dumpall --clean --if-exists -h $PGHOST -U $PGUSER > /staging/db/authentik.sql
```

The plan then backs up `/staging` plus the read-only volume mounts under `/volumes`.

The hook is `ON_ERROR_FATAL`: if the dump fails, no snapshot is made and the error hook
fires. A backup without a fresh dump is worse than no backup.

**No `.env` files in the backup.** They hold secrets, and secrets belong in the password
manager. After a disaster you recreate them from `.env.example` — a checklist as much as a
template. What the backup does hold is what you cannot regenerate: the database dump, the
media, and `acme.json`.

## Notifications

`curl` to `https://ntfy.vanlook.dev/backups` with the `backup` user's token, not the
Shoutrrr integration: shoutrrr's ntfy service sends no `Authorization` header, so it
cannot use a token. One message on success, one with priority `high` on any error.

## Setup, once

```bash
cp .env.example .env     # R2 keys, restic password, DB password, ntfy token
chmod 600 .env
docker compose up -d     # config/config.json is bind-mounted, nothing to seed
```

Then open the UI: it asks to create an admin account, and the repo needs one click on
**Initialize** the first time (Backrest creates the restic repo for you).

## Changing the plan later

`config/config.json` is bind-mounted into the container, so there is one file: the one in
git. Edit it and restart, or change the plan in the UI and commit the diff:

```bash
git diff stacks/backrest/config/config.json
```

Four things to know, all of them measured rather than assumed:

- **A directory, not a file mount.** Backrest rewrites the config by writing a temp file
  and renaming it; a bind-mounted *file* cannot be renamed (`Resource busy`), so every UI
  save would fail silently.
- **The container runs as root.** It has to: `acme.json` inside the traefik volume is
  mode 600 root:root, and the `.env` files under `/srv/devops` are root-only too. Running
  as a normal user makes the backup skip `acme.json` with `permission denied` — the one
  file you cannot recreate cheaply.
- **Root writes, you read.** After a UI change Backrest rewrites the file as root. To keep
  git able to read it, give your user a read ACL once per clone:

  ```bash
  sudo apt install -y acl          # setfacl lives in the acl package; it is in base_packages
  sudo setfacl -R -m u:$USER:rw stacks/backrest/config
  sudo setfacl -d -m u:$USER:rw stacks/backrest/config   # applies to new files too
  ```

  Without it, both `git add` and your editor fail with `permission denied` after a UI save.
  No `acl` package wanted? `sudo chown $USER stacks/backrest/config/config.json` after each
  UI change does the same, by hand.
- **`.bak` files pile up.** Backrest writes `config.json.bak.<timestamp>` next to the
  config; `.gitignore` covers them.

`config.json` holds no secrets: the repository URI and password use `${VAR}` expansion,
resolved from the environment.
