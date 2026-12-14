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

### De build in CI

CI draait `uv run zensical build --clean`, bouwt de image voor `linux/arm64` en pusht die
naar GHCR als `:sha` en `:latest`. De deploy-job daarna staat beschreven bij
[Deployment](../deploy.md): die schrijft de sha in `.env`, vervangt de container en
controleert of de nieuwe versie echt draait.
