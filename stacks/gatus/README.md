# gatus stack

Status page on `status.vanlook.dev`, monitoring the services it is part of. Monitors are
declarative (`config.yaml`), so there is no UI clicking and nothing to lose when the
container is rebuilt.

## What is checked

Eight endpoints, all over the public hostname: can a visitor on the internet reach it?
A failure therefore means the whole path broke -- DNS, Cloudflare, Traefik, TLS,
middleware or the container -- not just one component.

Everything except `docs`, `ntfy` and the status page sits behind Authentik, so the
expected answer is `302` to the login page. `client.ignore-redirect: true` is what makes
that assertable: without it Gatus follows the redirect, lands on the login page and
reports `200`, which would also pass with the service itself down.

| Endpoint | URL | Condition |
|---|---|---|
| docs | `https://docs.vanlook.dev/` | `200`, cert > 72h, < 2 s |
| ntfy | `https://ntfy.vanlook.dev/v1/health` | `200`, `.healthy == true`, cert > 72h |
| authentik | `https://auth.vanlook.dev/-/health/live/` | `200`, cert > 72h |
| traefik | `https://traefik.vanlook.dev/` | `302`, cert > 72h |
| linkwarden | `https://links.vanlook.dev/` | `302`, cert > 72h |
| shoka | `https://app.vanlook.dev/` | `302`, cert > 72h |
| backrest | `https://backrest.vanlook.dev/` | `302`, cert > 72h |
| status page | `https://status.vanlook.dev/health` | `200`, cert > 72h |

What this deliberately does not check: whether the application behind the login page
works. A `302` proves the route and the SSO gate, nothing more. Container-level health is
covered by the compose healthchecks, which Traefik also uses to decide whether to route
at all.

## Alerts

A failing endpoint publishes to the `alerts` topic on ntfy after 3 consecutive failures,
and sends a resolved message after 2 successes. The `gatus` ntfy user can only write to
that one topic: it cannot read history and cannot touch `backups`.

The alert URL is `http://ntfy:80`, the container on the shared `proxy` network -- not the
public hostname. Deliberate: if Traefik or the certificate breaks, the monitoring must
still be able to tell you about it. The monitors themselves do use the public hostnames,
because those have to test the whole path.

## Public, on purpose

No forward-auth here. If Authentik breaks, this page has to stay up to say so -- and it
is the one page a teacher can open without an account.

## Adding a monitor

Copy an endpoint block. Traefik needs nothing extra: the hostname is already routed.
