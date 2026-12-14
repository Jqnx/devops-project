# Authentik

## Algemeen doel

Authentik is een identity provider. Je hebt er één plek waar gebruikers, wachtwoorden,
groepen en tweestapsverificatie staan, en andere applicaties sturen mensen daar naartoe om
te vragen of ze binnen mogen. Dat kan op twee manieren: als OIDC-provider, waarbij de
applicatie zelf een token komt halen, of als forward-auth-poort, waarbij de reverse proxy
eerst bij Authentik gaat vragen en pas daarna het verkeer doorlaat.

Hier is het dat tweede. Daardoor kan een dienst die zelf geen login heeft toch achter SSO
zitten.

## Motivatie

De opdracht vraagt dat de diensten afgeschermd zijn met authenticatie. Dat kan met een
wachtwoordbestand in de proxy, maar dan beheer je gebruikers in een tekstbestand en heb je
geen groepen, geen sessies en geen plaats voor een tweede factor. Authentik geeft één login
voor alle diensten, en de configuratie staat in YAML in de repository.

De alternatieve optie was Authelia. Dat is lichter: één configuratiebestand en forward-auth.
Ik ben toch naar Authentik gegaan omdat blueprints providers, applicaties en de
outpost-binding declaratief maken. Authentik's OIDC provider is staat ook veel verder dan die
van Authelia. Dit is voor mij zeer interessant naar de toekomst toe, wanneer ik dit wil implementeren.
Ook staat bij Authelia bijna alles in configuratie-bestanden, inclusief gebruikers.
Dit maakt de flow om nieuwe gebruikers toe te voegen niet aangenaam.

De nadelen: het zijn vier containers (server, worker, PostgreSQL en Redis)
in plaats van één. De healthcheck duurt ook ongeveer 90 seconden bij de eerste start, omdat
de migraties dan moeten lopen.

## Technische opmerkingen

### Vier containers

`server` doet de requests en `worker` de achtergrondtaken, zoals het opruimen van sessies en
het synchroniseren van de outpost. `postgresql` en `redis` hangen enkel op
`authentik_internal`. De worker heeft dezelfde omgeving als de server, maar niet de
bootstrap-variabelen. Die maken het admin-account aan.

### Blueprints in plaats van klikken

Alles staat in `stacks/authentik/blueprints/`, read-only gemount in de container. Authentik
past wijzigingen binnen enkele seconden toe zonder herstart.

| Bestand              | Inhoud                                                        |
| -------------------- | ------------------------------------------------------------- |
| `10-ntfy.yaml`       | provider + applicatie voor `ntfy.vanlook.dev`                 |
| `20-app.yaml`        | provider + applicatie voor `app.vanlook.dev`                  |
| `30-mfa.yaml`        | de MFA-stage, nu op `skip`                                    |
| `40-backrest.yaml`   | provider + applicatie voor `backrest.vanlook.dev`             |
| `50-traefik.yaml`    | provider + applicatie voor `traefik.vanlook.dev`              |
| `60-linkwarden.yaml` | provider + applicatie voor `links.vanlook.dev`                |
| `90-outpost.yaml`    | de providerlijst van de embedded outpost, en zijn browser-URL |

Blueprint-records leven in de database. Als je een bestand verwijdert, blijft het record met
de objecten die het aangemaakt heeft staan. Die moet je met de hand opruimen.

### Hoe forward-auth werkt

Traefik stuurt elke request eerst naar
`http://authentik-server:9000/outpost.goauthentik.io/auth/traefik`. De outpost antwoordt dan
met een redirect naar de login, of met de request uitgebreid met de headers
`X-authentik-username`, `X-authentik-groups`, `X-authentik-email`, `X-authentik-name` en
`X-authentik-uid`. De dienst erachter hoeft zelf niets over SSO te weten.

Daarom staat `aliasHeadersStrategy: delete` aan de Traefik-kant. Anders kan een client die
headers zelf meesturen.

### Twee dingen die je niet mag vergeten in de blueprints

De authorization flow is de implicit-consent-flow. Anders krijgt elke bezoeker een scherm
om toestemming te geven voor iets wat hij al deed. De outpost heeft daarnaast
`authentik_host_browser: https://auth.vanlook.dev` nodig, anders stuurt hij browsers na de
redirect naar `http://localhost`.

### MFA staat uit, voorlopig uit

`30-mfa.yaml` zet `not_configured_action: skip`, dus niemand wordt verplicht om een TOTP-app
te koppelen. Dit is gedaan om de lectoren een demo account te kunnen geven.
De blueprint blijft in de repository staan voor later.

Terug aanzetten is twee regels in dat bestand:

```yaml
not_configured_action: configure
configuration_stages:
  - !Find [
      authentik_stages_authenticator_totp.authenticatortotpstage,
      [name, default-authenticator-totp-setup],
    ]
```

### Rate limiting in twee snelheden

De Authentik-router is gesplitst. Er is een router voor de UI en de assets
(`priority=10`, `ratelimit@file`) en een strengere voor `/flows`, `/application/o/token` en
`/application/o/authorize` (`priority=100`, `auth-ratelimit@file`). Bij een test met 25
requests kreeg ik 11 keer een 200 en 14 keer een 429 op `/flows`, terwijl `/` gewoon 25 keer
200 gaf. Zo kan je nog steeds inloggen, maar wordt het raden van wachtwoorden duur.

### Een dienst toevoegen

Kopieer `60-linkwarden.yaml` naar het volgende vrije nummer en pas slug, host en beschrijving
aan. Voeg één `!Find`-regel toe aan de `providers`-lijst in `90-outpost.yaml`. Zet daarna
`authentik@file` in de middlewarelijst van die router.
