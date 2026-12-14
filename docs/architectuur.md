# Architectuur

De VM heeft twee soorten netwerken. Het `proxy`-netwerk hangt aan Traefik en aan alle
publieke diensten. Daarnaast heeft elke stack een eigen `internal`-netwerk waar zijn
database op zit. Alleen Traefik publiceert poorten naar buiten.

## Poorten

| Van buiten | Van binnen |
|---|---|
| 2223 (SSH, enkel sleutels) | alleen verkeer tussen de containers |
| 80 (redirect naar HTTPS) | |
| 443 (Traefik) | |

Geen enkele container publiceert een poort, behalve Traefik. De databases zijn van buiten
niet bereikbaar, ook niet als je de firewall zou openzetten, want ze hangen niet aan een
netwerk waar je van buiten iets op kan bereiken.

## Beveiligingslagen

1. **OCI Security List.** Alleen 2223, 80 en 443 staan open.
2. **ufw.** Zelfde drie poorten, standaard alles dicht.
3. **Traefik.** TLS, security headers en rate limiting. `aliasHeadersStrategy: delete`
   zorgt dat een client geen `X-authentik-*`-header kan meesturen.
4. **Authentik.** Forward-auth op elke dienst, behalve de statuspagina en deze site.
5. **Containers.** Gepinde images, `no-new-privileges`, en geen poorten die naar buiten
   wijzen.

## Waarom ik geen poorten publiceer

Docker schrijft zelf iptables-regels en gaat daarmee langs ufw. Eén regel zoals
`ports: 5432:5432` zet je database op het publieke internet, ook al denk je dat de
firewall dichtstaat. Daarom gebruik ik geen `ports:` en loopt al het verkeer via Traefik.
