# Diensten

Acht publieke hostnames, elk in een eigen map onder `stacks/`. Eén compose-project per
dienst, met de config ernaast. Iets aanpassen aan een dienst betekent dus één map openen.

| Stack                       | Hostname                                               | Wat                                                 | Netwerk                          |
| --------------------------- | ------------------------------------------------------ | --------------------------------------------------- | -------------------------------- |
| [traefik](traefik.md)       | [`traefik.vanlook.dev`](https://traefik.vanlook.dev)   | Reverse proxy, TLS, dashboard                       | `proxy` + `socket`               |
| [authentik](authentik.md)   | [`auth.vanlook.dev`](https://auth.vanlook.dev)         | Single sign-on en forward-auth                      | `proxy` + `internal`             |
| [linkwarden](linkwarden.md) | [`links.vanlook.dev`](https://links.vanlook.dev)       | Bookmarks met archief en zoekfunctie                | `proxy` + `internal`             |
| [shoka](shoka.md)           | [`app.vanlook.dev`](https://app.vanlook.dev)           | Mijn eigen applicatie                               | `proxy`                          |
| [ntfy](ntfy.md)             | [`ntfy.vanlook.dev`](https://ntfy.vanlook.dev)         | Meldingen van back-ups en deployments               | `proxy`                          |
| [gatus](gatus.md)           | [`status.vanlook.dev`](https://status.vanlook.dev)     | Statuspagina, monitors als code                     | `proxy`                          |
| [backrest](backrest.md)     | [`backrest.vanlook.dev`](https://backrest.vanlook.dev) | Back-ups: scheduler en web-UI                       | `proxy` + drie externe netwerken |
| [zensical](zensical.md)     | [`docs.vanlook.dev`](https://docs.vanlook.dev)         | Deze site: statische build, plus de deploy-pijplijn | `proxy`                          |

## Twee soorten netwerken

Alleen Traefik publiceert poorten. Elke dienst met een database zet die database op een
eigen `internal`-netwerk dat nergens anders aan hangt.

| Netwerk               | Wie                                 | Bereikbaar van buiten |
| --------------------- | ----------------------------------- | --------------------- |
| `proxy`               | Traefik, alle publieke diensten     | ja, via Traefik       |
| `authentik_internal`  | Authentik, PostgreSQL, Redis        | nee                   |
| `linkwarden_internal` | Linkwarden, PostgreSQL, Meilisearch | nee                   |
| `socket`              | Traefik, socket-proxy               | nee                   |

Backrest hangt als enige aan meerdere netwerken, omdat het de databases moet kunnen
dumpen. Het heeft geen poort openstaan behalve zijn UI via Traefik.

## Een dienst toevoegen

1. Maak het DNS-record aan: in Cloudflare een CNAME van `naam` naar `vanlook.dev`, op
   **DNS only**. Zonder dat record bestaat de hostname niet, en dan komt er ook geen
   verkeer aan.
2. Maak `stacks/<naam>/` aan met een `compose.yml` en een `.env.example`.
3. Zet de Traefik-labels op de container. Moet de dienst achter SSO, voeg dan
   `authentik@file` toe aan de middlewares.
4. Zet een blueprint in `stacks/authentik/blueprints/` en voeg één regel toe aan
   `90-outpost.yaml`.
5. Zet hem in de nav van deze site en in de tabel hierboven.
