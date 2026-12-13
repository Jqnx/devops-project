# linkwarden stack

Bookmark manager on `links.vanlook.dev`: links, full-page archives, screenshots and
full-text search. Behind Authentik, like every other UI here.

## Three containers, on purpose

| Container | Role | Network |
|---|---|---|
| `linkwarden` | Next.js app, port 3000 | `proxy` + `internal` |
| `postgres` | its own database, `linkwarden` / `linkwarden` | `internal` only |
| `meilisearch` | full-text index | `internal` only |

The database and the search index are **not** on the proxy network, so neither is
reachable from the internet -- that is the requirement about "the database is not a
public service", and this database is deliberately not Authentik's.

## First start

```bash
cp .env.example .env && chmod 600 .env    # three secrets, see the comments inside
docker compose up -d
docker compose logs -f linkwarden         # prisma migrations run on boot
```

Then open the UI and **register** the first account — that one is the admin. Registration
is open by default, because with an empty database and registration disabled there is no
way in at all. Once your account exists, set `NEXT_PUBLIC_DISABLE_REGISTRATION: "true"` in
`compose.yml` and recreate the container to stop further sign-ups; access is gated by
Authentik anyway.

## Notes

- `NEXT_PUBLIC_*` variables are read at runtime, not baked into the image: changing one
  needs `docker compose up -d --force-recreate`, not a rebuild. Check with
  `curl -s http://linkwarden:3000/api/v1/config` (from inside the proxy network).
- `NEXTAUTH_URL` must end in `/api/v1/auth`. Without that suffix the login callback
  bounces to the wrong path and you get a redirect loop that looks like a proxy problem.
- The app writes archives and previews to `/data/data`, so the root filesystem is not
  read-only. That is the price of an archiving app.
- No healthcheck on the app container: the image has no shell and no `wget`, and
  Linkwarden has no stable health endpoint. Traefik routes as soon as it listens.
