# Back-ups

Backrest is de scheduler en de web-UI. Restic doet het werk en Cloudflare R2 is de
bestemming. De UI staat op `backrest.vanlook.dev`, achter Authentik.

## Wat er geback-upt wordt

Elke nacht, in deze volgorde:

1. **De pre-backup hook.** Eén commando dat drie artefacten in `/staging/db/` zet:
   `pg_dumpall` van de Authentik-cluster, `pg_dumpall` van Linkwarden en `sqlite3 .backup`
   van Shoka's database.
2. **restic.** `/staging` plus de read-only mounts onder `/volumes`: `authentik_media`,
   `authentik_certs`, `traefik_acme` en `linkwarden_data`. Daar zitten de archieven en
   previews van Linkwarden in.
3. **forget en prune.** Eerst de retentie toepassen, daarna opruimen.

De databases worden gedumpt en niet live gekopieerd. Een bestand kopiëren van een draaiende
database geeft een back-up die je pas bij de restore ziet stukgaan.

De `.env`-bestanden gaan er bewust niet in. Ze staan in mijn wachtwoordmanager, en na een
ramp maak ik ze opnieuw aan met `.env.example` als checklist.

## Waarom `.backup` en geen `cp`

Shoka's database draait in WAL-modus. SQLite schrijft een wijziging eerst naar een
logbestand (`shoka.db-wal`) en zet die pas bij een checkpoint over naar `shoka.db`. Daarnaast
ligt er `shoka.db-shm`, dat alleen een index over dat logbestand bijhoudt en zelf geen data is.

Die bestanden horen bij elkaar en veranderen op verschillende momenten. Kopieer je ze niet op
hetzelfde ogenblik, dan sluit het logboek niet meer aan op de database en verdwijnen er
schrijfacties zonder foutmelding. Tijdens een checkpoint kan je zelfs een half weggeschreven
pagina meenemen.

`.backup` gebruikt de back-up-API van SQLite en maakt in één keer een consistent bestand dat
geen logboek meer nodig heeft. De applicatie kan ondertussen blijven doorwerken.

## Wat er bewust niet in gaat

`authentik_pgdata`, `linkwarden_pgdata` en `app_shoka-data` niet, want die worden gedumpt.
`shoka-cache` en `linkwarden_meili` niet, want dat is cache en een zoekindex die je opnieuw
kan opbouwen. `ntfy_ntfy-lib` ook niet: gebruikers, ACL's en tokens worden bij elke start uit
`server.yml` en `.env` gegenereerd. `ntfy_ntfy-cache` en `gatus_gatus-data` zijn cache en
monitoringhistoriek.

## Waarom een hook en geen cron

De dump is een `CONDITION_SNAPSHOT_START`-hook met `ON_ERROR_FATAL`. Mislukt de dump, dan
maakt Backrest geen snapshot en gaat de foutmelding uit. Een back-up zonder verse dump is
erger dan geen back-up, want dan denk je dat je gedekt bent.

## De opslag: Cloudflare R2

R2 is de object storage van Cloudflare en spreekt het S3-protocol. Restic hoeft dus niet te
weten dat hij bij Cloudflare staat: hij krijgt een endpoint, een bucket en een access key, en
gebruikt die als elke andere S3-opslag. Ik heb voor R2 gekozen omdat de gratis tier 10 GB opslag
geeft en er geen kosten zijn voor egress.

De bucket is privé. Restic versleutelt alles client-side voordat er iets naar buiten gaat,
dus in de bucket staan enkel versleutelde blokken en zonder
`RESTIC_PASSWORD` kan Cloudflare er niets mee. De repository-URI wordt in `config.json`
opgebouwd uit de omgeving:

```
s3:https://${R2_ACCOUNT_ID}.r2.cloudflarestorage.com/${R2_BUCKET}
```

De vier waarden (`R2_ACCOUNT_ID`, `R2_BUCKET`, `R2_ACCESS_KEY_ID`, `R2_SECRET_ACCESS_KEY`)
staan in `stacks/backrest/.env` en niet in `config.json`. Daarnaast zet `config.json` zelf
`AWS_DEFAULT_REGION=auto`, want de R2-endpoint accepteert elke regio maar restic verwacht er
een. De restic-password en de twee databasewachtwoorden voor de hook staan in diezelfde
`.env`.

## Retentie en verificatie

| Instelling  | Waarde                                                                         |
| ----------- | ------------------------------------------------------------------------------ |
| Retentie    | 7 daily / 4 weekly / 6 monthly                                                 |
| Off-site    | Cloudflare R2, ander account en andere provider dan de Oracle-VM               |
| Prune       | zondag 05:00 UTC                                                               |
| Integriteit | zondag 04:00 UTC, `check --read-data-subset=10%`                               |
| Meldingen   | ntfy-topic `backups`: één bij succes en één met prioriteit `high` bij een fout |
| Restore     | via de Backrest-UI, of met de `restic`-binary in de container                  |

Backrest heeft geen ingebouwde waarschuwing voor "de laatste snapshot is te oud". De
dagelijkse succesmelding vervangt dat: als die uitblijft, is er iets mis.

## De sleutel

Het restic-wachtwoord staat in `stacks/backrest/.env` op de server, in mijn
wachtwoordmanager en op papier. Zonder dat wachtwoord is de back-up decor. Het staat bewust
niet in de back-up zelf, net als de `.env` van Backrest met de R2-sleutels.

## Waar het staat

| Onderdeel | Pad                                                           |
| --------- | ------------------------------------------------------------- |
| Stack     | `stacks/backrest/`: compose, Dockerfile, `config/config.json` |
| Meldingen | `scripts/notify.sh` en de curl-hooks in `config.json`         |
| Secrets   | `stacks/backrest/.env` (mode 600, nooit in git)               |

`config/config.json` is bind-gemount, dus het bestand in git is de configuratie die draait.
De container draait als root, nodig voor `acme.json` met mode 600, en de map heeft een
schrijf-ACL voor de eigenaar van de repo (package `acl`). Er staan geen geheimen in: de
repository-URI en het wachtwoord gebruiken `${VAR}`, die Backrest uit de omgeving invult.
