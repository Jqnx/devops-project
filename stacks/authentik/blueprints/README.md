# Blueprints

One file per service, plus one shared file for the outpost.

| File | Contains |
|---|---|
| `10-ntfy.yaml` | proxy provider + application for `ntfy.vanlook.dev` |
| `20-app.yaml` | proxy provider + application for `app.vanlook.dev` |
| `90-outpost.yaml` | the provider list of the embedded outpost, and its browser URL |

## Adding a service

1. Copy `20-app.yaml` to the next free number and change the slug, host and description.
2. Add one `!Find` line to the `providers` list in `90-outpost.yaml`.
3. Add the Traefik labels to that service's compose file.

Blueprints are picked up from the mount within seconds; no restart. Deleting a file
leaves its database record and the objects it created behind, so clean those up by hand.

`!Find`-rules: the authorization flow is the implicit-consent one (no extra click for
forward auth), and the outpost needs `authentik_host` set to the public URL or it sends
browsers to `http://localhost` after the redirect.

## Known race: the outpost blueprint can report `error`

When you add a provider in one file and bind it in `90-outpost.yaml` in the same pass,
the outpost entry can fail once because the provider is not committed yet: the status
shows `error` while the binding itself worked (the outpost has the provider). Re-apply
`90-outpost.yaml` -- or touch the file so its hash changes -- and it turns `successful`.
Check the effect, not the colour: `GET /api/v3/outposts/instances/` lists the providers.
