# Linkwarden

## Algemeen doel

Linkwarden is een bookmarkmanager. Je bewaart een link en hij slaat naast de URL ook een
volledige kopie van de pagina op: HTML, PDF en een screenshot. Daardoor blijft een artikel
leesbaar als de site verdwijnt of achter een paywall verdwijnt. Er is ook een zoekindex en
je kan in gedeelde collections werken.

## Motivatie

De opdracht vraagt minstens één applicatie met een database, waarbij de database zelf geen
publieke dienst is en de database van de authenticatie niet meetelt.

Ik bewaar artikels en documentatie die ik later terug wil vinden. Een bladwijzer in de
browser doet dat niet, want de pagina is weg of veranderd tegen dat je hem nodig hebt.
Linkwarden slaat de pagina zelf op, dus dat archief blijft van mij.
Het is ook cross-platform, dus heb ik gesynchroniseerde bladwijzers tussen bv. mijn desktop en mijn laptop.

Ik gebruik momenteel Raindrop al, maar vindt een open-source alternatief, waar ik zelf controle heb over
de data een mooiere oplossing.

## Technische opmerkingen

### Drie containers

| Container     | Rol                                     | Netwerk              |
| ------------- | --------------------------------------- | -------------------- |
| `linkwarden`  | Next.js-app, poort 3000                 | `proxy` + `internal` |
| `postgres`    | eigen database, user en db `linkwarden` | alleen `internal`    |
| `meilisearch` | zoekindex                               | alleen `internal`    |

De database en de zoekindex hangen niet op `proxy`, dus ze zijn van het internet niet
bereikbaar. Deze database is met opzet niet die van Authentik.

### Meilisearch

De volledige-tekstzoekopdracht over de opgeslagen pagina's loopt via Meilisearch. PostgreSQL
doet alleen de metadata. De index is uit de database te herbouwen en staat daarom niet in de
back-up.

### `NEXTAUTH_URL` moet op `/api/v1/auth` eindigen

Zonder die suffix belandt de login-callback op het verkeerde pad en krijg je een redirect-lus
die op een proxyprobleem lijkt.

### `NEXT_PUBLIC_*` wordt bij het starten gelezen

Die variabelen zitten niet in het image gebakken. Een wijziging vraagt dus
`docker compose up -d --force-recreate` en geen rebuild.

### Registratie

Het eerste account maak je zelf aan in de UI en dat wordt de beheerder. Daarna staat
registratie open tot je `NEXT_PUBLIC_DISABLE_REGISTRATION: "true"` zet en de container
herstart.

### Geen healthcheck

Het image heeft geen shell en geen `wget`, en Linkwarden heeft geen stabiele health-endpoint.
Traefik routeert dus zodra de app luistert. De check in Gatus controleert of de route en de
SSO-poort werken.
