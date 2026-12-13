# Deployment

Eén push naar `main` die `docs/` raakt, zet binnen twee minuten een nieuwe versie op
`docs.vanlook.dev`. Geen handmatige stap, en de site draait altijd op een commit die in
git staat.

## De keten

```mermaid
flowchart LR
    A["push naar main"] --> B["zensical build --clean"]
    B --> C["docker buildx --platform linux/arm64"]
    C --> D["push naar GHCR<br/>:sha en :latest"]
    D --> E["ssh naar de VPS"]
    E --> F["TAG=sha in stacks/docs/.env"]
    F --> G["compose pull + up -d"]
    G --> H{"image bevat de sha?"}
    H -- nee --> X["job faalt<br/>GitHub mailt"]
    H -- ja --> I["curl docs.vanlook.dev"]
    I --> J["klaar"]
```

Vijf stappen, en de laatste twee zijn het verschil tussen "gepusht" en "gedeployed": de
job kijkt naar de image die de container écht draait, en pas daarna of de pagina antwoordt.
Faalt een van beide, dan is de run rood en krijg je mail.

## Waarom geen Watchtower

Een agent die de registry pollt en containers herstart is minder werk om op te zetten, maar
je levert controle in: geen idee welke commit er draait, geen moment waarop je kan terugrollen,
en de agent heeft schrijfrechten op je hele Docker-daemon. Deze opzet doet het omgekeerde:
de VPS initieert niets, GitHub duwt één commando over SSH, en de tag in `.env` is het
bewijs van wat er draait.

## Wat je één keer instelt

### Op de VPS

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
Dat is ook de reden om hier géén root-sleutel te gebruiken.

### In GitHub

| Secret | Waarde |
|---|---|
| `DEPLOY_HOST` | publiek IP of hostname van de VPS |
| `DEPLOY_PORT` | `2223` |
| `DEPLOY_USER` | `deploy` |
| `DEPLOY_SSH_KEY` | inhoud van `~/.ssh/github-docs-deploy` (privé, met `-----BEGIN`-regels) |
| `DEPLOY_KNOWN_HOSTS` | inhoud van `~/.ssh/known_hosts.docs` |

`StrictHostKeyChecking=yes` met die known_hosts is geen formaliteit: zonder die pin kan
alles wat zich tussen de runner en je VPS zet de deploy onderscheppen.

## Terugrollen

De vorige versies blijven in GHCR staan, dus terugrollen is één variabele:

```bash
cd /srv/devops/stacks/docs
TAG=<oude sha> docker compose up -d
```

Daarna de sha in `.env` laten staan, anders springt een `docker compose up` na een reboot
terug naar de oude waarde. Of terugrollen via git (`git revert` + push), dan doet de
pijplijn hetzelfde werk en blijft de historiek kloppen.

## Waarom `latest` blijft bestaan

`latest` is voor lokaal testen en voor `docker pull` zonder na te denken. In productie
gebruikt de stack de sha, want twee machines die `latest` trekken kunnen verschillend
draaien zonder dat iemand iets veranderd heeft. De workflow pusht beide, de deploy gebruikt
alleen de sha.

## Beperking die je moet kennen

De image wordt enkel voor `linux/arm64` gebouwd, want dat is wat de A1 draait. Op een
amd64-laptop werkt `docker pull ghcr.io/jqnx/devops-docs:<sha>` wel, maar `up` niet
(`exec format error`). Lokaal testen doe je met `TAG=local` en een eigen build, of je voegt
`linux/amd64` toe aan de platforms — tegen de prijs van een verdubbelde buildtijd.
