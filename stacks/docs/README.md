# docs stack

Deploys the rendered documentation site on `docs.vanlook.dev`.

## Local preview

```bash
cd <repo root>
uv run zensical build --clean
docker build -t ghcr.io/jqnx/devops-docs:local .
cd stacks/docs && docker compose up -d
```

For writing, skip Docker entirely and use `uv run zensical serve` from the repo root.

## Deploy

CI renders the site, builds the image for `linux/arm64` and pushes
`ghcr.io/jqnx/devops-docs:<git-sha>`. On the host: `TAG=<sha> docker compose pull && up -d`.
