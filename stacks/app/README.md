# app stack

Shoka -- the collection organizer, Go backend plus SvelteKit frontend in one image,
on `app.vanlook.dev` behind Authentik. Source: https://github.com/Jqnx/Shoka

## Two logins, on purpose

Authentik gates the hostname; Shoka then asks for its own account. The first account
created in Shoka's setup wizard owns the instance. That is deliberate -- the app is
usable without the proxy (locally, on the LAN), so it cannot rely on a header only
the proxy can set.

## First start

```bash
cp .env.example .env && chmod 600 .env
# BETTER_AUTH_SECRET: openssl rand -base64 32
# LIBRARY_PATH: host path of the collection
docker compose up -d && docker compose logs -f app
```

Open the UI: everything redirects to the setup wizard.

1. **Account** -- the first account becomes the administrator.
2. **Library** -- name, category, and the path *inside* the container: `/library`.
3. **First scan** -- cover and metadata generation continues in Admin -> Jobs.

## Notes

- `ORIGIN` must be the public URL. Set it to anything else and every form post comes
  back as a CSRF error, which looks like a broken proxy.
- The library mount is `:ro`. Shoka reads the collection and writes only covers,
  metadata and its database, all inside the volumes.
- Tag `latest` moves with every merge to main. Pin `TAG=sha-<commit>` for a deploy you
  can reproduce; CI publishes both.
- `/app/data` holds the SQLite database and `config.yaml`; `/cache` is regenerable.
  Only the first is worth backing up, and it is dumped with `.backup` rather than
  copied live -- see `docs/backup.md`.
