# Gatus

## Algemeen doel

Gatus is een uptime-monitor en statuspagina. Hij roept op een interval een lijst URL's aan
en controleert of het antwoord klopt: statuscode, inhoud van de body, response-tijd en
hoelang het certificaat nog geldig is. Het resultaat komt op een publieke pagina. Bij
herhaald falen stuurt hij een melding.

## Motivatie

De statuspagina is het enige onderdeel van deze setup dat een bezoeker zonder account kan
openen. Daardoor is het ook de pagina die moet blijven staan als de rest stuk is. Als
Authentik plat ligt, moet er iets zijn dat dat zegt.

Uptime Kuma is de populairste keuze maar ik koos toch voor Gatus. Kuma beheer je via de UI en
de monitors leven in een SQLite-bestand in een volume. Mijn monitoringconfiguratie staat dus
niet in git, ik kan ze niet in een diff bekijken, en ze is weg als het volume het begeeft. Bij
Gatus is de monitorlijst een `config.yaml` naast de compose-file, die dezelfde behandeling
krijgt als alle andere configuratie in dit project.

Het nadeel is dat elke wijziging aan de monitors een commit en een herstart van de container is.

## Technische opmerkingen

### Acht endpoints over de publieke hostname

De vraag is telkens of een bezoeker erop geraakt. Een fout betekent dus dat het hele pad
stuk is: DNS, Cloudflare, Traefik, TLS, middleware of de container.

| Endpoint     | URL                                       | Conditie                  |
| ------------ | ----------------------------------------- | ------------------------- |
| docs         | `https://docs.vanlook.dev/`               | `200`, cert > 72 u, < 2 s |
| ntfy         | `https://ntfy.vanlook.dev/v1/health`      | `200`, `.healthy == true` |
| authentik    | `https://auth.vanlook.dev/-/health/live/` | `200`                     |
| traefik      | `https://traefik.vanlook.dev/`            | `302`                     |
| linkwarden   | `https://links.vanlook.dev/`              | `302`                     |
| shoka        | `https://app.vanlook.dev/`                | `302`                     |
| backrest     | `https://backrest.vanlook.dev/`           | `302`                     |
| statuspagina | `https://status.vanlook.dev/health`       | `200`                     |

### Waarom 302 en niet 200

De diensten achter Authentik antwoorden met een redirect naar de login. Daarvoor heb ik
`client.ignore-redirect: true` gezet. Zonder dat volgt Gatus de redirect, komt hij op de
loginpagina en meet hij `200`. Dan slaagt de check ook als de dienst zelf plat ligt. Met die
instelling controleer ik de 302 zelf: geen route geeft 404, een dode container geeft 502, en
als de forward-auth faalt-open gaat krijg ik een 200 waar ik een 302 verwacht.

### Wat het niet controleert

Of de applicatie achter de login werkt. Een `302` bewijst de route en de SSO-poort en niets
meer. Draait Linkwarden met een kapotte database, dan blijft deze pagina groen. De
compose-healthchecks vangen een deel op: Traefik routeert niet naar een ongezonde container,
dus dan zie ik een 404 of 502 in plaats van een 302.

### Certificaatverval

`[CERTIFICATE_EXPIRATION] > 72h` staat op elke HTTPS-endpoint. Daar merk je een verlopen
certificaat op vóór een bezoeker het ziet.

### Meldingen

Na 3 opeenvolgende fouten gaat er een bericht naar het `alerts`-topic op ntfy. Na 2 successen
volgt een opgelost-melding. Die drempel van drie is er voor korte netwerkhaperingen.

### Geen login

Deze hostname staat niet achter forward-auth. Zie [ntfy](ntfy.md) voor waarom de alerting-URL
intern is en de monitors niet.
