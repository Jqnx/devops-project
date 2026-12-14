# Zensical

## Algemeen doel

Zensical is een statische sitegenerator. Je schrijft de inhoud in Markdown en hij bouwt daar
een map HTML van die je als statische site kan hosten. Er is geen database en geen code die
op de server draait. Deze site werkt zo: elke pagina komt uit een `.md`-bestand in `docs/` en
wordt bij elke push opnieuw gebouwd. Zensical komt van de makers van MkDocs Material, leest
MkDocs-configuratie en heeft Mermaid en zoeken ingebouwd.

## Motivatie

Ik wilde de documentatie in Markdown in git. Zo staat de uitleg naast de
code en gaat ze mee in dezelfde history.

Hugo was het eerste idee. Dat is snel, maar het werkt met Go-templates en een eigen
thema-opbouw. Voor een handvol pagina's is dat meer configuratie dan inhoud. MkDocs Material
lag daarna voor de hand, maar daar stopt de ontwikkeling in mei 2027, en de opvolger van
dezelfde makers is Zensical. Docusaurus heb ik niet genomen omdat het React en hydratatie
meesleept, en de zoekfunctie draait bij Algolia, dus de index staat bij een derde partij.

Zensical is klein: één Python-pakket, één `zensical.toml`, en de build duurt minder dan een
seconde. Mermaid-diagrammen en zoeken werken zonder extensies.

## Technische opmerkingen

### De site en de stack

| Helft    | Waar                                 | Wat                                      |
| -------- | ------------------------------------ | ---------------------------------------- |
| De site  | `docs/` + `zensical.toml` in de root | Markdown, gebouwd door Zensical          |
| De stack | `stacks/docs/`                       | `nginx:alpine` met de gebouwde site erin |

De stack bouwt niets, hij serveert. Daarom staat `docs/` in de root en niet in `stacks/docs/`:
de documentatie beschrijft de repo en is zelf geen dienst. De build gebeurt in CI en de
uitvoer (`site/`) staat in `.gitignore`.

### Configuratie

`zensical.toml` bevat de naam van de site, de link naar de repo en de nav. De nav is een lijst
van kopjes met het pad van de pagina, met `diensten` als groep. Een pagina die niet in de nav
staat, wordt wel gebouwd maar nergens gelinkt.

### Lokaal

```bash
uv run zensical serve        # schrijven: live reload op http://localhost:8000
uv run zensical build --clean && docker build -t ghcr.io/jqnx/devops-docs:local .
cd stacks/docs && docker compose up -d      # testen zoals het in productie draait
```

`zensical serve` volstaat om tekst te schrijven. De Docker-route gebruik ik als ik de
nginx-config, de 404-pagina of de cacheheaders heb aangeraakt.

### De keten

Als ik iets naar `main` push dat `docs/` raakt gaat dit door een CI/CD pipeline.
In deze workflow wordt de nieuwe image automatisch gedeployed.

```mermaid
flowchart TB
    A["push naar main"] --> B["build<br/>zensical + image linux/arm64"]
    B --> C["push naar GHCR<br/>:sha en :latest"]
    C --> D["deploy<br/>ssh naar de VPS"]
    D --> E["TAG=sha in .env<br/>compose pull + up -d"]
    E --> F{"image bevat de sha?"}
    F -- nee --> X["job rood<br/>GitHub mailt"]
    F -- ja --> G["curl docs.vanlook.dev"]
    G --> H["klaar"]
```

De laatste twee stappen zijn het verschil tussen "gepusht" en "gedeployed". De job kijkt eerst
of de container wel de image met die sha draait, en pas daarna of de pagina antwoordt. Faalt
een van de twee, dan is de run rood en krijg ik een notificatie mail van GitHub.

### Wat je één keer instelt

Op de VPS:

```bash
ssh-keygen -t ed25519 -f ~/.ssh/github-docs-deploy -C "github-actions@docs" -N ""
ssh-copy-id -i ~/.ssh/github-docs-deploy.pub -p 2223 deploy@<vps>
ssh-keyscan -p 2223 <vps> > ~/.ssh/known_hosts.docs
```

De publieke sleutel komt in `/home/deploy/.ssh/authorized_keys`. De Ansible-taak gebruikt
`state: present`, dus een volgende `bootstrap.yml`-run laat de sleutel staan. Wil je hem
declaratief, zet de publieke helft dan in `admin_extra_authorized_keys` in
`ansible/group_vars/all.yml`.

`deploy` zit via `docker_users` in de docker-groep, dus `docker compose` werkt zonder sudo.
Daarom gebruik ik hier ook geen root-sleutel.

In GitHub:

| Secret               | Waarde                                                                     |
| -------------------- | -------------------------------------------------------------------------- |
| `DEPLOY_HOST`        | publiek IP of hostname van de VPS                                          |
| `DEPLOY_PORT`        | `2223`                                                                     |
| `DEPLOY_USER`        | `deploy`                                                                   |
| `DEPLOY_SSH_KEY`     | inhoud van `~/.ssh/github-docs-deploy` (privé, met de `-----BEGIN`-regels) |
| `DEPLOY_KNOWN_HOSTS` | inhoud van `~/.ssh/known_hosts.docs`                                       |

`StrictHostKeyChecking=yes` met die known_hosts is belangrijk. Zonder die pin kan alles
wat zich tussen de runner en de VPS zet de deploy onderscheppen.

### Terugrollen

De vorige versies blijven in GHCR staan, dus terugrollen is één variabele:

```bash
cd /srv/devops/stacks/docs
TAG=<oude sha> docker compose up -d
```
