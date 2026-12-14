# Backrest

## Algemeen doel

Backrest is een web-UI en scheduler bovenop restic. Restic zelf is een back-upprogramma dat
incrementele, versleutelde snapshots naar een opslaglocatie schrijft. Het is snel en
betrouwbaar, maar het is een CLI zonder geheugen: geen planning, geen geschiedenis, geen
meldingen. Backrest heeft deze wel. Je beheert er plannen, retentie en hooks in een interface,
en je ziet er welke snapshots er zijn.

## Motivatie

De opdracht vroeg een duidelijke back-upstrategie. Mijn eigen eis daarbij was dat het als
container zou draaien met een web-UI, zodat ik kan zien wat er gebeurd is zonder een terminal
open te hebben.

Backrest zet de planning, de retentie, de hook en de geschiedenis op één plek.
De engine blijft restic, dus de snapshots zijn nog steeds met de CLI te openen.
Ik heb ook voor Backrest gekozen omdat het speciale documentatie heeft over Docker backups.

## Technische opmerkingen

### Wat wanneer loopt

| Taak                             | Wanneer             | Waar                           |
| -------------------------------- | ------------------- | ------------------------------ |
| back-up                          | dagelijks 03:00 UTC | plan `nightly`                 |
| forget (retentie)                | na elke back-up     | 7 daily / 4 weekly / 6 monthly |
| prune                            | zondag 05:00 UTC    | repository `r2`                |
| check (`--read-data-subset=10%`) | zondag 04:00 UTC    | repository `r2`                |

### De pre-backup hook

Backrest levert restic, rclone en curl, maar geen `pg_dump` en geen `sqlite3`. Het image
voegt die toe, en de hook dumpt alles wat een lopende database niet als bestand mag
weggeschreven worden:

```
pg_dumpall --clean --if-exists -h $PGHOST -U $PGUSER > /staging/db/authentik.sql
PGPASSWORD=$LINKWARDEN_PGPASSWORD pg_dumpall -h linkwarden-postgres -U linkwarden > /staging/db/linkwarden.sql
sqlite3 /volumes/shoka_data/shoka.db ".backup '/staging/db/shoka.sqlite'"
```

### Waarom `.backup` en geen `cp`

Shoka's database draait in WAL-modus. SQLite schrijft een wijziging eerst naar een
logbestand (`shoka.db-wal`) en zet die pas bij een checkpoint over naar `shoka.db`. Daarnaast
ligt er `shoka.db-shm`, dat alleen een index over dat logbestand bijhoudt en zelf geen data is.

Die bestanden horen bij elkaar en veranderen op verschillende momenten. Kopieer je ze niet op
hetzelfde ogenblik, dan sluit het logboek niet meer aan op de database en verdwijnen er
schrijfacties zonder foutmelding. Tijdens een checkpoint kan je zelfs een half weggeschreven
pagina meenemen.

`.backup` gebruikt de back-up-API van SQLite en maakt in één keer een consistent bestand dat
geen logboek meer nodig heeft. De applicatie kan ondertussen blijven doorwerken.

### ON_ERROR_FATAL

Als de dump mislukt, maakt Backrest geen snapshot en gaat de foutmelding uit.

### Wat er niet in gaat

De `.env`-bestanden niet. Na een ramp maak je ze opnieuw aan met `.env.example` als checklist.
Belangrijke secrets worden best opgeslagen in een wachtwoordmanager of iets vergelijkbaar.

### Meldingen via curl

De Shoutrrr-integratie van Backrest stuurt geen `Authorization`-header mee en kan dus geen
ntfy-token gebruiken. Daarom staat er een gewone `curl` naar `https://ntfy.vanlook.dev/backups`.

### Vier dingen die je moet weten

Een map mounten en geen bestand. Backrest herschrijft zijn config door een tijdelijk bestand
te schrijven en te hernoemen, en een bind-mounted bestand kan je niet hernoemen. Je krijgt
`Resource busy` en elke opslag uit de UI faalt dan stil.

Na een wijziging in de UI is `config.json` van root. Doe dan
`sudo chown $USER stacks/backrest/config/config.json`, of geef je user één keer een ACL.

Backrest schrijft daarnaast `config.json.bak.<tijdstip>` naast de config. `.gitignore` dekt
die bestanden.

`config.json` bevat geen secrets. De repository-URI en het wachtwoord gebruiken `${VAR}` en
Backrest vult die uit de omgeving in.
