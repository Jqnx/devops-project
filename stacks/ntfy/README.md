# ntfy stack

Notifications for the backup job and CI on `ntfy.vanlook.dev`. Users, roles and ACLs are
provisioned from `server.yml`, so the whole auth setup is in git; only the publish token
comes from `.env`.

## Two routers, on purpose

| Router | Matches | Auth |
|---|---|---|
| `ntfy-api` | `POST`/`PUT`, `/v1/*`, `/<topic>/{sse,ws,json}` | ntfy token + ACL |
| `ntfy-ui` | everything else (the web app) | Authentik forward-auth |

A backup script cannot do an SSO redirect, so the API path is protected by ntfy's own
credentials instead. `auth-default-access: deny-all` means anonymous access gets 403 on
either path, and the `backup` user has `wo`: it can publish but not read your history.

## Test

```bash
curl -s https://ntfy.vanlook.dev/v1/health                     # {"health":true}
curl -H "Authorization: Bearer $NTFY_PUBLISH_TOKEN" \
     -d "backup finished" https://ntfy.vanlook.dev/backups     # publish
curl -s https://ntfy.vanlook.dev/backups/json                  # 403: anonymous
curl -u jan:<password> https://ntfy.vanlook.dev/backups/json  # read as admin
```

## Note

The web app sits behind Authentik *and* ntfy's own login. That is deliberate (defence in
depth), but it means two logins in a browser. Drop `authentik@file` from the `ntfy-ui`
router if that annoys you more than it protects you.
