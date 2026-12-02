# Back-ups

## Wat er geback-upt wordt

Per nacht, in deze volgorde:

1. `pg_dump` van de Authentik-database en van de app-database naar een staging-map.
2. De SQLite-bestanden (`ntfy`, `gatus`) en `acme.json` mee in dezelfde map.
3. restic kopieert die map plus de mediakanalen naar Backblaze B2.

De databases worden gedumpt, niet live gekopieerd: een bestand kopiëren van een draaiende
database geeft een back-up die je pas bij de restore ziet stukgaan.

## Retentie en verificatie

| Instelling | Waarde |
|---|---|
| Retentie | 7 daily / 4 weekly / 6 monthly |
| Off-site | andere provider dan de host |
| Integriteit | wekelijkse `restic check` |
| Actualiteit | alert via ntfy als de nieuwste snapshot ouder is dan 36 uur |

De timer is een systemd-unit met `Persistent=true`, zodat een gemiste run na een reboot
ingehaald wordt.

## De sleutel

Het restic-wachtwoord staat in de wachtwoordmanager en op papier. Zonder dat wachtwoord is
de back-up decor, en het staat bewust niet in de back-up zelf.
