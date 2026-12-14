# Restore

Twee scenario's. Een restore die je nooit getest hebt, is een aanname en geen back-up.

## Logboek

| Datum | Scenario | Resultaat |
|---|---|---|
| _nog in te vullen_ | database + `acme.json` | |
| _nog in te vullen_ | lockout (ufw/sshd) | |

## Scenario 1: database terugzetten

Een snapshot bevat drie artefacten onder `db/`: `authentik.sql`, `linkwarden.sql` en
`shoka.sqlite`. De Postgres-dumps zijn volledige clusters, gemaakt met `--clean --if-exists`,
dus je speelt ze terug in een lege database.

```bash
restic snapshots                                  # kies de juiste snapshot
restic restore <id> --target /tmp/rst

cd /srv/devops/stacks/authentik
docker compose stop server
docker compose exec -T postgresql psql -U authentik -d postgres < /tmp/rst/staging/db/authentik.sql
docker compose start server

cd /srv/devops/stacks/linkwarden
docker compose stop linkwarden
docker compose exec -T postgres psql -U linkwarden -d linkwarden < /tmp/rst/staging/db/linkwarden.sql
docker compose start linkwarden
```

Voor Shoka volstaat het om het bestand terug te zetten op zijn plaats. `shoka.sqlite` is een
consistent image van de database. Zet de container stop en kopieer het bestand naar
`/var/lib/docker/volumes/app_shoka-data/_data/shoka.db`, met de juiste eigenaar:

```bash
install -o 1000 -g 1000 /tmp/rst/staging/db/shoka.sqlite /var/lib/docker/volumes/app_shoka-data/_data/shoka.db
```

## Scenario 2: buitengesloten

Zie [De host inrichten](bootstrap.md). Je gaat via de console met *Create local connection*,
en met het recovery-wachtwoord uit `~/.ansible/secrets/`.
