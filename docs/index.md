# DevOps-setup

Deze site beschrijft de setup die ik voor het DevOps-project gebouwd heb: welke diensten
er draaien, hoe verkeer binnenkomt, hoe er geback-upt wordt en waarom elke keuze zo
gemaakt is.

Alles draait op één Oracle Cloud VM die ik zelf beheer. Er is geen managed dienst in het
pad: reverse proxy, authenticatie, database en back-ups zijn allemaal dingen die ik zelf
opzet en onderhoud.

## Wat er draait

| Dienst | Waar | Functie |
|---|---|---|
| Deze pagina | `docs.vanlook.dev` | Toelichting, statisch gebouwd uit Markdown |
| Authentik | `auth.vanlook.dev` | Single sign-on voor alle andere diensten |
| Eigen app | `app.vanlook.dev` | Zelfgeschreven webhook-relay met eigen database |
| ntfy | `ntfy.vanlook.dev` | Meldingen van back-ups en deployments |
| Gatus | `status.vanlook.dev` | Publieke statuspagina, monitors als code |

## Hoe verkeer binnenkomt

```mermaid
flowchart TB
    B(["Browser"]) -->|"HTTPS 443"| CF["Cloudflare DNS<br/>*.vanlook.dev"]
    CF --> TR["Traefik<br/>TLS · rate limit · security headers"]
    TR -->|"forward-auth"| AU["auth.vanlook.dev<br/>Authentik"]
    TR --> DOCS["docs.vanlook.dev"]
    TR --> APP["app.vanlook.dev"]
    TR --> NTFY["ntfy.vanlook.dev"]
    TR --> ST["status.vanlook.dev"]
```

Traefik termineert TLS met een Let's Encrypt-certificaat voor `vanlook.dev` en
`*.vanlook.dev`. Elke dienst behalve de statuspagina zit achter Authentik; de
statuspagina is bewust publiek.

## Verder lezen

- [Architectuur](architectuur.md) — netwerken, poorten en wat waar aan hangt
- [Back-ups](backup.md) — wat er geback-upt wordt en hoe dat gecontroleerd wordt
- [Wijzigingen](changes.md) — wat je moet aanpassen voor de meest voorkomende ingrepen
