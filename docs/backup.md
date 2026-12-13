# Back-ups

Backrest is de scheduler en de web-UI; restic doet het werk en Cloudflare R2 is de
bestemming. De UI staat op `backrest.vanlook.dev`, achter Authentik.

## Wat er geback-upt wordt

Per nacht, in deze volgorde:

1. **Pre-backup hook** — één commando, drie artefacten in `/staging/db/`: `pg_dumpall` van
   de Authentik-cluster, `pg_dumpall` van Linkwarden, en `sqlite3 .backup` van Shoka's
   database.
2. **restic** — `/staging` plus de read-only mounts onder `/volumes`:
   `authentik_media`, `authentik_certs`, `traefik_acme` en `linkwarden_data` (de archieven
   en previews).
3. **forget** — retentie toepassen, daarna `prune`.

De databases worden gedumpt, niet live gekopieerd: een bestand kopiëren van een draaiende
database geeft een back-up die je pas bij de restore ziet stukgaan.

**Ook bewust niet mee:** de `.env`-bestanden. Die staan in je wachtwoordmanager; na een
ramp maak je ze opnieuw aan met `.env.example` als checklist.

**Waarom `.backup` en geen `cp`:** Shoka's database draait in WAL-modus. Op het moment van
schrijven stond er 110 kB in `shoka.db` en 1,3 MB in `shoka.db-wal` — een kopie van dat
eerste bestand mist dus bijna al het recente werk, en je merkt het pas bij de restore.
`.backup` levert één consistent bestand van 590 kB met `integrity_check: ok`.

**Bewust niet mee:** `authentik_pgdata`, `linkwarden_pgdata` en `app_shoka-data` (worden
gedumpt), `shoka-cache` en `linkwarden_meili` (cache en zoekindex, allebei te herbouwen), `ntfy_ntfy-lib` (gebruikers,
ACL's en tokens worden bij elke start uit `server.yml` + `.env` gegenereerd),
`ntfy_ntfy-cache` en `gatus_gatus-data` (cache en monitoringhistoriek).

## Waarom een hook en geen cron

De dump is een `CONDITION_SNAPSHOT_START`-hook met `ON_ERROR_FATAL`. Mislukt de dump, dan
maakt Backrest géén snapshot en gaat de foutmelding uit. Een back-up zonder verse dump is
erger dan geen back-up, want je denkt dat je gedekt bent.

## Retentie en verificatie

| Instelling | Waarde |
|---|---|
| Retentie | 7 daily / 4 weekly / 6 monthly |
| Off-site | Cloudflare R2 — ander account en andere provider dan de Oracle-VM |
| Prune | zondag 05:00 UTC |
| Integriteit | zondag 04:00 UTC, `check --read-data-subset=10%` |
| Meldingen | ntfy-topic `backups`: één bij succes, één met prioriteit `high` bij fout |
| Restore | via de Backrest-UI, of met de `restic`-binary in de container |

Backrest heeft geen "waarschuw als de laatste snapshot te oud is". De dagelijkse
succesmelding is daar de vervanging voor: blijft die uit, dan is er iets mis.

## De sleutel

Het restic-wachtwoord staat in `stacks/backrest/.env` op de server, in de
wachtwoordmanager en op papier. Zonder dat wachtwoord is de back-up decor, en het staat
bewust niet in de back-up zelf — net als de `.env` van Backrest, die de R2-sleutels bevat.

## Waar het staat

| Onderdeel | Pad |
|---|---|
| Stack | `stacks/backrest/` — compose, Dockerfile, `config/config.json` |
| Meldingen | `scripts/notify.sh` en de curl-hooks in `config.json` |
| Secrets | `stacks/backrest/.env` (mode 600, nooit in git) |

`config/config.json` is bind-gemount, dus het bestand in git is de configuratie die draait; de container draait als root (nodig voor `acme.json`, mode 600) en de map heeft een schrijf-ACL voor de eigenaar van de repo (package `acl`). Het bevat geen geheimen: de repository-URI en het wachtwoord gebruiken
`${VAR}`-expansie, die Backrest uit de omgeving invult.
