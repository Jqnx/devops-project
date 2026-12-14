# Shoka

## Algemeen doel

Shoka is een organizer en reader voor een mangacollectie. Je zet hem op een map met archieven,
hij indexeert wat erin zit, haalt metadata en covers op en toont daarna een bibliotheek met
een lezer in de browser. Er is ook een sectie voor audiowerk.

Het is geen bestaande tool. Het is mijn eigen project, dat ik buiten school schrijf: Go voor
de API, SvelteKit voor de interface en SQLite als database.

## Motivatie

De opdracht vraagt minstens één applicatie die ik zelf geschreven heb.
Shoka bestond al en ik werk er al ~2 jaar aan. Hierdoor moest ik dus niet speciaal
iets nieuws maken voor dit project.

## Technische opmerkingen

### Eén image, twee processen

`ghcr.io/jqnx/shoka` bevat de Go-API en de SvelteKit-server. CI bouwt `amd64` en `arm64` op
native runners en publiceert `latest` plus `sha-<commit>` als manifest lists. De A1 is ARM64,
dus dat is geen detail.

### Eén gepubliceerde poort

De Go-API bindt op `127.0.0.1:8080` en is enkel bereikbaar via de in-process `/api/*`-proxy
van SvelteKit op `:3000`. De API is dus van buiten niet te bereiken.

### `ORIGIN` is de valkuil

```yaml
ORIGIN: https://app.vanlook.dev
```

Zet je daar `http://localhost:3000`, dan komt elke form-post terug als CSRF-fout en lijkt het
probleem bij de proxy te zitten. SvelteKit gebruikt `ORIGIN` voor de CSRF-checks en voor de
cookies, dus het moet de URL zijn die je in de browser ziet.

### Twee logins

Authentik staat vóór de hostname en Shoka vraagt daarna zijn eigen account. De
app werkt ook zonder proxy, lokaal of op de LAN, en kan dus niet vertrouwen op een header die
alleen de proxy zet. Het eerste account uit de setup-wizard is de beheerder.
Ik heb plannen om OIDC ondersteuning toe te voegen in de toekomst, wanneer dit dan geen probleem meer vormt.

### Volumes

| Mount                        | Inhoud                           | Back-up                       |
| ---------------------------- | -------------------------------- | ----------------------------- |
| `shoka-data` → `/app/data`   | SQLite-database en `config.yaml` | gedumpt met `sqlite3 .backup` |
| `shoka-cache` → `/cache`     | cache                            | nee, regenereerbaar           |
| `$LIBRARY_PATH` → `/library` | de collectie, read-write         | nee, die heb je al            |

De wizard vraagt het pad binnen de container: `/library`, niet je hostpad.

De mount staat op read-write, want Shoka kan metadata in de archieven zelf schrijven. Daardoor moet
de map op de host schrijfbaar zijn voor de user waarmee de container draait, dus voor
`PUID`/`PGID` (1000:1000):

```bash
sudo chown -R 1000:1000 /srv/library
```

### Healthcheck zonder shell-tools

Het image heeft geen `wget` en geen `curl`, alleen `node`:

```yaml
healthcheck:
  test:
    [
      "CMD",
      "node",
      "-e",
      "fetch('http://127.0.0.1:3000/').then(r=>process.exit(r.status<500?0:1)).catch(()=>process.exit(1))",
    ]
```

SvelteKit antwoordt al voordat de Go-API zijn eerste migratie gedaan heeft, dus dit is een
liveness-check en geen readiness-check. Zonder deze healthcheck routeert Traefik naar een
container die nog niet luistert. Dat gaf bij een herstart 30 tot 40 seconden een 404.

Ik ga buiten dit vak ook nog onderzoeken hoe ik precies een goede healthcheck implementatie kan toevoegen.
Zodat dit in de toekomst beter en makkelijker werkt.

### Back-up

SQLite draait in WAL-modus, dus het recente werk staat in `shoka.db-wal` en niet in
`shoka.db`. Zie [Back-ups](../backup.md) voor waarom de dump met `.backup` gebeurt.
