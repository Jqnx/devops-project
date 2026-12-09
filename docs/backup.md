# Back-ups

## Wat er geback-upt wordt

Per nacht, in deze volgorde:

1. `pg_dump` van de Authentik-database en van de app-database naar een staging-map.
2. De SQLite-bestanden (`ntfy`, `gatus`) en `acme.json` mee in dezelfde map.
3. restic kopieert die map plus de mediakanalen naar Cloudflare R2 (S3-compatibel).

De databases worden gedumpt, niet live gekopieerd: een bestand kopiëren van een draaiende
database geeft een back-up die je pas bij de restore ziet stukgaan.

## Retentie en verificatie

| Instelling | Waarde |
|---|---|
| Retentie | 7 daily / 4 weekly / 6 monthly |
| Off-site | Cloudflare R2 — ander account en andere provider dan de Oracle-VM |
| Integriteit | wekelijkse `restic check` |
| Actualiteit | alert via ntfy als de nieuwste snapshot ouder is dan 36 uur |

De drie taken staan in `deploy/cron.d/restic-backup` en worden met `scripts/install-cron.sh`
geïnstalleerd. Cron haalt een gemiste run na een reboot **niet** in — daarom is de
actualiteitscheck geen extraatje maar de compensatie: die meldt binnen 36 uur dat er iets
niet liep.

Waarom R2: 10 GB gratis, geen kosten voor egress (een volledige restore kost dus niets) en
S3-compatibel, dus restic praat er zonder extra gereedschap mee. Nadeel: het zit in hetzelfde
Cloudflare-account als de DNS, dus de API-token is beperkt tot die ene bucket.

## De sleutel

Het restic-wachtwoord staat in de wachtwoordmanager en op papier. Zonder dat wachtwoord is
de back-up decor, en het staat bewust niet in de back-up zelf.

## Waar het staat

| Onderdeel | Pad |
|---|---|
| Back-upscript | `scripts/backup.sh` |
| Actualiteitscheck | `scripts/check-backup-freshness.sh` |
| Integriteitscheck | `scripts/check-repo-integrity.sh` |
| Meldingen | `scripts/notify.sh` → topic `backups` |
| Secrets | `scripts/backup.env` (mode 600, nooit in git) |
| Cron en logrotate | `deploy/cron.d/restic-backup`, `deploy/logrotate/restic-backup` |
| Installatie | `sudo scripts/install-cron.sh` (eenmalig, na de deploy) |

Het script draait als **root**, want `/var/lib/docker` is mode 710 en alleen root kan de
volumes lezen. Het slaat `.env`-bestanden mee op, maar `scripts/backup.env` bewust niet:
dat bestand bevat de sleutels van deze repository.
