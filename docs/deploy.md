# Deployment

Deze quick start zet de hele setup vanaf nul op. De stappen staan in de volgorde waarin je ze
moet doen. De code en alle configuratie staan in de repository.
Alleen de waarden die je zelf moet invullen, staan per stack in het `.env.example`-bestand.

In deze uitleg wordt mijn eigen `vanlook.dev` domein gebruikt als voorbeeld. Vervang het met je eigen domeinnaam.

Requirements:

- een Oracle Cloud-account
- een domein bij Cloudflare
- een GitHub-repo met deze code
- een desktop/laptop met `ansible`, `docker` en `ssh`
- eigen ssh key
- een Cloudflare R2-bucket voor de back-ups (de gratis tier volstaat)

## 1. De instance en de firewall

Maak de instance aan, voeg je ssh key toe en reserveer een publiek IPv4-adres.
Zet in de OCI Security List drie poorten open: TCP 22 en 2223 voor SSH, en 80 en 443 voor Traefik.
Poort 22 sluit je na stap 3.

Noteer het IP-adres. Dat gebruik je in de volgende twee stappen.

## 2. DNS bij Cloudflare

Eén A-record voor de apex, en daarnaast een CNAME per dienst die naar de apex wijst. Alle
records staan op **DNS only** (grijze wolk, dus zonder proxy).

| Type  | Naam          | Waarde                 |
| ----- | ------------- | ---------------------- |
| A     | `vanlook.dev` | het IP van de instance |
| CNAME | `auth`        | `vanlook.dev`          |
| CNAME | `docs`        | `vanlook.dev`          |
| CNAME | `links`       | `vanlook.dev`          |
| CNAME | `app`         | `vanlook.dev`          |
| CNAME | `ntfy`        | `vanlook.dev`          |
| CNAME | `status`      | `vanlook.dev`          |
| CNAME | `backrest`    | `vanlook.dev`          |
| CNAME | `traefik`     | `vanlook.dev`          |

Cloudflare vult de zone aan: `auth` wordt `auth.vanlook.dev`. Een nieuwe dienst is één CNAME
erbij, en in de DNS-zone zie je meteen welke hostnames er bestaan.

## 3. De host klaarzetten

```bash
cd ansible
ansible-galaxy install -r requirements.yml
$EDITOR inventory/hosts.yml                      # vul ansible_host in, vervang ssh_key met je eigen
ansible-playbook bootstrap.yml -e ansible_port=22
```

Een nieuwe instance luistert nog op poort 22, vandaar de override. Daarna luistert SSH op
2223 en is `deploy` de account waarmee je werkt. Test dat voor je verdergaat:

```bash
ssh -p 2223 deploy@<ip>
```

Wat je daarna nog moet doen: poort 22 dichtzetten in de Security List. De firewall en de
hardening zelf staan beschreven op [De host inrichten](bootstrap.md).

## 4. De repo en de secrets op de server

```bash
sudo mkdir -p /srv/devops
sudo git clone https://github.com/Jqnx/devops-project.git /srv/devops
sudo chown -R deploy:deploy /srv/devops
```

Ga dan stap voor stap door elke stack en vul de `.env` in.

```bash
cp .env.example .env && $EDITOR .env
```

Een aantal belangrijke:

- Cloudflare-token: _Zone → DNS → Edit_ en _Zone → Zone → Read_
- ntfy tokens: `docker run --rm --entrypoint ntfy binwiederhier/ntfy:v2.38.3 token generate`

## 5. De stacks starten

De netwerken `proxy` en `socket` maakt het playbook aan. Doe daarna, per stack:

```bash
cd /srv/devops/stacks/traefik   && docker compose up -d
cd ../authentik                 && docker compose up -d
cd ../ntfy                      && docker compose up -d
cd ../gatus                     && docker compose up -d
cd ../linkwarden                && docker compose up -d
cd ../app                       && docker compose up -d
cd ../backrest                  && docker compose up -d
cd ../docs                      && docker compose up -d
```

Die volgorde is belangrijk. Traefik moet er staan omdat hij `proxy` en `socket`
gebruikt. Authentik en Linkwarden maken elk hun `internal`-netwerk aan, en Backrest hangt
daar later aan, dus die moet na hen komen. Controleer na afloop met `docker compose ps` in
elke map dat alles draait en dat de healthchecks groen zijn.

## 6. De eerste accounts

Open de UI's en maak de accounts aan. Dat kan niet via de blueprints, want wachtwoorden staan
niet in git.

1. **Authentik** op `auth.vanlook.dev`: controleer in de admin-UI dat de blueprints groen
   staan. Het admin-account komt uit de bootstrap-variabelen in `.env`.
2. **Shoka** op `app.vanlook.dev`: de setup-wizard vraagt een account, een bibliotheeknaam en
   het pad binnen de container (`/library`).
3. **Linkwarden** op `links.vanlook.dev`: registreer het eerste account, en zet daarna
   `NEXT_PUBLIC_DISABLE_REGISTRATION` op `"true"` en herstart de container.

## 7. Back-ups activeren

### De opslag: Cloudflare R2

1. Maak in het Cloudflare-dashboard een R2-bucket aan, niet publiek.
2. Maak onder _R2 → Manage R2 API Tokens_ een token met rechten _Object Read & Write_,
   beperkt tot die ene bucket. Dat geeft je een access key en een secret.
3. De Account ID staat op de R2-overzichtspagina.
4. Zet de vier waarden in `stacks/backrest/.env`: `R2_ACCOUNT_ID`, `R2_BUCKET`,
   `R2_ACCESS_KEY_ID` en `R2_SECRET_ACCESS_KEY`.

Daarnaast zet je in dezelfde `.env` een eigen `RESTIC_PASSWORD`. Dat is de sleutel van de
repository: genereer hem met `openssl rand -base64 32` en bewaar hem buiten de back-up, in de
wachtwoordmanager en eventueel op papier. Raak je dat wachtwoord kwijt, dan is de back-up
onleesbaar.

### De repository initialiseren

Backrest initialiseert de restic-repository zelf bij de eerste keer dat je hem opent. Draai
daarna één handmatige snapshot om te zien dat de hook werkt:

```bash
docker exec backrest sh -c 'ls -la /staging/db'     # drie artefacten na een run
```

En test de melding, zodat je weet dat ntfy bereik is:

```bash
docker exec backrest sh -c 'curl -fsS -H "Authorization: Bearer ***" -d "test" https://ntfy.vanlook.dev/backups'
```

Een lege uitvoer met exitcode 0 betekent dat het bericht aankwam.

## 8. CI/CD voor de docs

De enige image die CI bouwt is de documentatiesite. De workflow
(`.github/workflows/docs.yml`) loopt bij een push naar `main` die `docs/`, `zensical.toml`,
`Dockerfile`, `stacks/docs/` of de workflow zelf raakt:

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

De job `image` bouwt de site en pusht de image voor `linux/arm64` naar GHCR met twee tags:
`:sha` en `:latest`. De job `deploy` hangt met `needs: image` aan die eerste, draait alleen
op `main`, logt in via SSH en schrijft `TAG=<sha>` in `stacks/docs/.env`. Hij controleert
daarna of de container die sha draait en of de pagina antwoordt.

Zet deze vijf secrets in de repository-instellingen:

| Secret               | Waarde                                                                            |
| -------------------- | --------------------------------------------------------------------------------- |
| `DEPLOY_HOST`        | IP van de VPS                                                                     |
| `DEPLOY_PORT`        | `2223`                                                                            |
| `DEPLOY_USER`        | `deploy`                                                                          |
| `DEPLOY_SSH_KEY`     | privésleutel voor CI (`ssh-keygen -t ed25519 -f ~/.ssh/github-docs-deploy -N ""`) |
| `DEPLOY_KNOWN_HOSTS` | `ssh-keyscan -p 2223 <ip>`                                                        |

De publieke helft van die sleutel hoort in `/home/deploy/.ssh/authorized_keys`. Een
Ansible-run laat hem staan, of je zet hem in `admin_extra_authorized_keys` voor je start.

## 9. Een update uitrollen

Voor de docs volstaat een push naar `main`. Voor de andere stacks pas je de tag in de
compose-file aan, commit je en draai je op de server:

```bash
cd /srv/devops && git pull
cd stacks/<naam> && docker compose pull && docker compose up -d
```

Terugrollen van de docs:

```bash
cd /srv/devops/stacks/docs && TAG=<vorige sha> docker compose up -d
```

## 10. Controleren dat alles werkt

Drie plaatsen, en als die drie kloppen werkt de setup:

1. `docker compose ps` en de healthchecks per stack.
2. `status.vanlook.dev`: die test elke hostname vanuit het internet.
3. Het `backup`-topic op ntfy: de nachtelijke back-up moet daar een melding achterlaten.
