# Architectuur

Eén VM, twee netwerklagen: `proxy` waar Traefik en de publieke diensten aan hangen, en per
stack een `internal` netwerk voor de databases. Enkel Traefik publiceert poorten.

## Poorten

| Van buiten | Van binnen |
|---|---|
| 2223 (SSH, key-only) | niets anders |
| 80 (redirect naar HTTPS) | |
| 443 (Traefik) | |

Geen enkele container publiceert een poort behalve Traefik. De databases zijn van buiten
niet bereikbaar, ook niet als je firewall ze zou doorlaten: ze hangen niet aan een
gepubliceerd netwerk.

## Beveiligingslagen

1. **OCI Security List** — 2223, 80 en 443.
2. **ufw** — default deny inkomend, dezelfde drie poorten.
3. **Traefik** — TLS, security headers, rate limiting, en `aliasHeadersStrategy: delete`
   tegen header-spoofing van de `X-authentik-*`-headers.
4. **Authentik** — forward-auth vóór elke dienst behalve de statuspagina.
5. **Containers** — gepinde images, non-root waar kan, `no-new-privileges`, geen
   gepubliceerde poorten.

## Waarom geen poorten publiceren

Docker schrijft zijn eigen NAT-regels en gaat daarmee langs ufw heen. Eén
`ports: 5432:5432` zet je database op het publieke internet, firewall of niet.
