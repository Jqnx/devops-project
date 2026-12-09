# gatus stack

Status page on `status.vanlook.dev`, monitoring the services it is part of. Monitors are
declarative (`config.yaml`), so there is no UI clicking and nothing to lose when the
container is rebuilt.

## What is checked

| Endpoint | URL | Condition |
|---|---|---|
| docs | `https://docs.vanlook.dev/` | `200` and under 2 s |
| ntfy | `https://ntfy.vanlook.dev/v1/health` | `200` and `.healthy == true` |
| authentik | `https://auth.vanlook.dev/-/health/live/` | `200` |

The checks go through Traefik over the public hostname, so they test the whole path --
DNS, TLS, router, container -- not just the container.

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
