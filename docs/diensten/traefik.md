# Traefik

## Algemeen doel

Traefik is een reverse proxy. Hij staat tussen het internet en de containers en beslist
op basis van hostname en pad welke container een request krijgt. Hij doet ook de TLS.
Het verschil met een klassieke proxy is dat hij zijn routing uit Docker-labels leest:
een container die start wordt vanzelf bereikbaar, zonder dat je een configuratiebestand
moet herladen.

## Motivatie

Ik wilde de routing naast de dienst hebben staan. Met labels in de compose-file staan de
hostname, de middlewarelijst en de interne poort in dezelfde map als de container. Je
opent één bestand en je ziet hoe die dienst van buiten bereikbaar wordt. Met één centraal
proxybestand moet je voor elke nieuwe dienst twee bestanden aanpassen die niet naast
elkaar liggen. Het is ook de reverse-proxy die we tijdens de theorie les hebben gezien.

Caddy was een ander alternatief. Voor één dienst was dat de betere keuze geweest: minder
concepten, automatisch HTTPS, geen labels. Ik heb het niet genomen omdat de routing dan in
een Caddyfile woont en niet bij de dienst. Traefik geeft daarnaast de twee dingen die de
opdracht vroeg: een middleware-keten (forward-auth, rate limiting, security headers) die
je per router kan toepassen, en een wildcard-certificaat via DNS-01.

Het nadeel is dat Traefik meer concepten heeft. Je moet entrypoints, routers, services,
middlewares en providers uit elkaar houden, en de config is YAML plus label-syntax.

## Technische opmerkingen

### Entrypoints

`web` op poort 80 doet niets anders dan redirecten. `websecure` op 443 is al het echte
verkeer. `internal` op 8081 is er voor de healthcheck van Traefik zelf.

### TLS staat op het entrypoint

```yaml
entryPoints:
  websecure:
    address: ":443"
    http:
      tls:
        certResolver: le
        domains:
          - main: vanlook.dev
            sans: ["*.vanlook.dev"]
```

Ik heb TLS niet per router gezet omdat een router met een eigen `tls`-sectie de
entrypoint-config volledig overschrijft. Dat geldt ook voor `tls: {}`. Zet je dat op één
router, dan verliest die het wildcard-certificaat en vraagt hij een los certificaat aan
voor alleen die hostname.

### Certificaten

Een wildcard-certificaat kan je alleen via DNS-01 aanvragen. Traefik schrijft daarvoor
`_acme-challenge`-TXT-records bij Cloudflare met een API-token. Dat token staat in een `.env`.
Tijdens het opzetten gebruikte ik de staging-CA van Let's Encrypt, productie staat klaar in dezelfde file.

DNS staat bij Cloudflare op DNS only. Met de proxy ervoor termineert Cloudflare de TLS
en ziet een bezoeker een Cloudflare-certificaat in plaats van het mijne.
Dan is mijn eigen ACME-setup onzichtbaar, en dat is net het deel dat ik wil
kunnen aanwijzen.

### Socket-proxy

Traefik leest de Docker-labels via `tecnativa/docker-socket-proxy` en niet rechtstreeks
van het socket. Die proxy hangt op een eigen `socket`-netwerk met `internal: true`. Alleen
Traefik zit op beide netwerken. Een container op `proxy` kan de Docker-API dus niet
bereiken.

De proxy heeft enkel `CONTAINERS`, `NETWORKS` en `INFO` aan staan, en `POST` staat uit.
De container draait nog steeds als root binnen zijn eigen namespace, want het Docker-socket is root-only.

### Middlewares

| Middleware              | Waar                                                         | Wat                                                          |
| ----------------------- | ------------------------------------------------------------ | ------------------------------------------------------------ |
| `authentik@file`        | alle diensten behalve docs en status                         | forward-auth naar de outpost                                 |
| `ratelimit@file`        | alles                                                        | ruim, voor normaal gebruik                                   |
| `auth-ratelimit@file`   | `/flows`, `/application/o/token`, `/application/o/authorize` | streng, voor endpoints die credentials aannemen              |
| `security-headers@file` | alles                                                        | HSTS, `nosniff`, frame deny, referrer- en permissions-policy |
| `compress@file`         | waar zinvol                                                  | gzip                                                         |

De auth-router heeft `priority=100` en de gewone router `priority=10`. Zo wint de strengere
regel op paden waar ze allebei op matchen.

`aliasHeadersStrategy: delete` staat op alle entrypoints. Zonder dat kan een client zelf
`X-authentik-username` meesturen en zich voordoen als iemand anders, zodra een dienst die
header vertrouwt.

### Het dashboard

```yaml
http:
  routers:
    dashboard:
      rule: "Host(`traefik.vanlook.dev`)"
      entryPoints: [websecure]
      service: api@internal
      middlewares: [authentik, security-headers, ratelimit]
```

Ik heb het dashboard in de file provider gezet en niet als label op de
Traefik-container. Zo hangt de router voor de proxy niet af van het feit dat Traefik
zichzelf via de socket-proxy moet vinden.

`api.insecure` staat uit. Daarmee zou de API zonder TLS en zonder auth op poort 8080 staan,
en die API toont alle routers, services en de certificaatstatus.
