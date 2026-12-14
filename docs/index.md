# DevOps-setup

Deze site beschrijft mijn DevOps-project: welke diensten er draaien, hoe verkeer
binnenkomt, hoe de back-ups werken en waarom ik die keuzes gemaakt heb.

Alles staat op één Oracle Cloud VM die ik zelf beheer. De reverse proxy, de
authenticatie, de databases en de back-ups heb ik allemaal zelf opgezet en onderhoud
ik zelf.

## Wat er draait

| Dienst                               | Waar                                                   | Functie                                             |
| ------------------------------------ | ------------------------------------------------------ | --------------------------------------------------- |
| [Deze pagina](diensten/zensical.md)  | [`docs.vanlook.dev`](https://docs.vanlook.dev)         | Toelichting, statisch gebouwd uit Markdown          |
| [Authentik](diensten/authentik.md)   | [`auth.vanlook.dev`](https://auth.vanlook.dev)         | Single sign-on voor alle andere diensten            |
| [Linkwarden](diensten/linkwarden.md) | [`links.vanlook.dev`](https://links.vanlook.dev)       | Bookmarks met archief, eigen PostgreSQL             |
| [Shoka](diensten/shoka.md)           | [`app.vanlook.dev`](https://app.vanlook.dev)           | Mijn eigen applicatie, Go + SvelteKit, eigen SQLite |
| [ntfy](diensten/ntfy.md)             | [`ntfy.vanlook.dev`](https://ntfy.vanlook.dev)         | Meldingen van back-ups en deployments               |
| [Gatus](diensten/gatus.md)           | [`status.vanlook.dev`](https://status.vanlook.dev)     | Publieke statuspagina, monitors als code            |
| [Backrest](diensten/backrest.md)     | [`backrest.vanlook.dev`](https://backrest.vanlook.dev) | Back-ups: scheduler en web-UI op restic             |
| [Traefik](diensten/traefik.md)       | [`traefik.vanlook.dev`](https://traefik.vanlook.dev)   | Dashboard, achter dezelfde SSO als de rest          |

> [!tip] Demo Accounts
>
> **Authentik:** demo:demo
>
> **Linkwarden:** demo:linkwardendemo
>
> **Shoka:** demo:shokademo

## Hoe verkeer binnenkomt

```mermaid
flowchart TB
    B(["Browser"]) -->|"HTTPS 443"| CF["Cloudflare DNS<br/>DNS only"]
    CF --> TR["Traefik<br/>TLS, rate limit, security headers"]
    TR -->|"forward-auth"| AU["auth.vanlook.dev<br/>Authentik"]
    TR --> DOCS["docs.vanlook.dev"]
    TR --> APP["app.vanlook.dev"]
    TR --> LW["links.vanlook.dev"]
    TR --> NTFY["ntfy.vanlook.dev"]
    TR --> ST["status.vanlook.dev"]
    TR --> BR["backrest.vanlook.dev"]
    TR --> TD["traefik.vanlook.dev"]
```

Traefik termineert TLS met een Let's Encrypt-certificaat voor `vanlook.dev` en
`*.vanlook.dev`. Alle diensten staan achter Authentik, behalve deze site en de
statuspagina.

## Verder lezen

- [Diensten](diensten/index.md): per stack wat er draait en waarom
- [Architectuur](architectuur.md): netwerken, poorten en wat waar aan hangt
- [De host inrichten](bootstrap.md): van kale instance naar geharde host
- [Deployment](deploy.md): van lege instance tot draaiende stack, en hoe CI/CD daar aansluit
- [Zensical](diensten/zensical.md): hoe deze site gebouwd wordt
- [Back-ups](backup.md): wat er geback-upt wordt en hoe dat gecontroleerd wordt
- [Restore](restore.md): terugzetten, met een echt uitgevoerde test
