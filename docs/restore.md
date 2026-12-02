# Restore

Twee scenario's, beide één keer echt uitgevoerd en gelogd. Een restore die je nooit test
is een aanname, geen back-up.

## Logboek

| Datum | Scenario | Resultaat |
|---|---|---|
| _nog in te vullen_ | database + `acme.json` | |
| _nog in te vullen_ | lockout (ufw/sshd) | |

## Scenario 1 — database terugzetten

```bash
restic snapshots                       # kies de juiste snapshot
restic restore <id> --target /tmp/rst
docker compose stop authentik-server
docker compose exec -T postgresql psql -U authentik -d authentik < /tmp/rst/dump.sql
docker compose start authentik-server
```

## Scenario 2 — buitengesloten

Zie de README van `ansible/`: Run Command via de Cloud Agent, de seriële console, of het
boot volume loskoppelen en op een tweede instance mounten.
