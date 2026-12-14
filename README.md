# DevOps-project: self-hosted stack op Oracle Cloud

Jan Van Look, GitHub [Jqnx](https://github.com/Jqnx). Repo: https://github.com/Jqnx/devops-project

Documentatie: https://docs.vanlook.dev/. Statuspagina: https://status.vanlook.dev/.

Deze repository bevat alles om de setup op te zetten: de diensten onder `stacks/`, de
Ansible-configuratie onder `ansible/`, de documentatie in `docs/` en de CI in
`.github/workflows/`.

> **Voor de lectoren:** De logingegevens van de demo accounts staan in [CREDENTIALS.md](CREDENTIALS.md).

## Wat er draait

| Dienst            | URL                           | Toegang                   |
| ----------------- | ----------------------------- | ------------------------- |
| Documentatie      | https://docs.vanlook.dev/     | publiek                   |
| Statuspagina      | https://status.vanlook.dev/   | publiek                   |
| Authentik         | https://auth.vanlook.dev/     | admin-account             |
| Shoka             | https://app.vanlook.dev/      | Authentik + eigen account |
| Linkwarden        | https://links.vanlook.dev/    | Authentik + eigen account |
| ntfy              | https://ntfy.vanlook.dev/     | Authentik + ntfy-account  |
| Backrest          | https://backrest.vanlook.dev/ | Authentik + eigen account |
| Traefik dashboard | https://traefik.vanlook.dev/  | Authentik                 |

De inloggegevens staan niet in deze repository, want secrets horen niet in git. Ze worden
samen met de inzending bezorgd of tijdens de demo getoond.

## Wat automatisch gaat en wat manueel is

| Onderdeel                                   | Automatisch                                 | Waar                           |
| ------------------------------------------- | ------------------------------------------- | ------------------------------ |
| Host: users, SSH, ufw, Docker, netwerken    | Ansible-playbook                            | `ansible/bootstrap.yml`        |
| Authenticatie en forward-auth               | blueprints in git                           | `stacks/authentik/blueprints/` |
| Routing en TLS                              | Traefik-labels en DNS-01                    | `stacks/*/compose.yml`         |
| Docs-site bouwen en uitrollen               | GitHub Actions                              | `.github/workflows/docs.yml`   |
| Back-ups                                    | Backrest met restic, hook voor de databases | `stacks/backrest/`             |
| Secrets                                     | **manueel**                                 | `.env` per stack, nooit in git |
| Eerste accounts en de bibliotheek van Shoka | **manueel**                                 | UI's, zie stap 8               |

## Manuele stappen

Deze stappen kan je niet in de repository zetten: het gaat over accounts bij externe
providers, wachtwoorden en dingen die je één keer in een UI doet. De nummers en titels zijn
dezelfde als in de quick start op https://docs.vanlook.dev/deploy/, waar ook de volledige
commando's staan.

In deze uitleg wordt mijn eigen `vanlook.dev` domein gebruikt als voorbeeld. Vervang het met je eigen domeinnaam.

### 1. De instance en de firewall

Een Always Free Ampere A1-instance (ARM64) met een gereserveerd publiek IPv4-adres. In de
OCI Security List staan TCP 2223 (SSH), 80 en 443 open. Poort 22 enkel voor de eerste
Ansible-run, daarna dicht.

### 2. DNS bij Cloudflare

Eén `A`-record voor de apex (`vanlook.dev`), en per dienst een `CNAME` naar de apex, allemaal
op **DNS only**:

`auth`, `docs`, `links`, `app`, `ntfy`, `status`, `backrest`, `traefik`.

### 3. De host klaarzetten

```bash
cd ansible
ansible-galaxy install -r requirements.yml
$EDITOR inventory/hosts.yml                      # ansible_host invullen en ssh_key veranderen
ansible-playbook bootstrap.yml -e ansible_port=22
```

Daarna luistert SSH op 2223 en is `deploy` de account waarmee je werkt.

### 4. De repo en de secrets op de server

```bash
sudo mkdir -p /srv/devops
sudo git clone https://github.com/Jqnx/devops-project.git /srv/devops
sudo chown -R deploy:deploy /srv/devops

cd /srv/devops/stacks
for s in traefik authentik ntfy gatus backrest linkwarden app docs; do
  cp "$s/.env.example" "$s/.env" && chmod 600 "$s/.env"
done
```

Wat er per stack in moet:

| Stack        | Variabelen                                                                                                                                                                                                                        |
| ------------ | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `traefik`    | `CF_DNS_API_TOKEN` (Zone → DNS → Edit én Zone → Zone → Read)                                                                                                                                                                      |
| `authentik`  | `AUTHENTIK_SECRET_KEY`, `AUTHENTIK_BOOTSTRAP_EMAIL`, `AUTHENTIK_BOOTSTRAP_PASSWORD`, `POSTGRES_PASSWORD` (optioneel: `AUTHENTIK_BOOTSTRAP_TOKEN`)                                                                                 |
| `ntfy`       | `NTFY_BACKUP_TOKEN`, `NTFY_GATUS_TOKEN`                                                                                                                                                                                           |
| `gatus`      | `NTFY_TOKEN` (dezelfde waarde als `NTFY_GATUS_TOKEN`)                                                                                                                                                                             |
| `backrest`   | `RESTIC_PASSWORD`, `R2_ACCOUNT_ID`, `R2_BUCKET`, `R2_ACCESS_KEY_ID`, `R2_SECRET_ACCESS_KEY`, `POSTGRES_PASSWORD` (zelfde als in `authentik/.env`), `LINKWARDEN_PGPASSWORD` (zelfde als in `linkwarden/.env`), `NTFY_BACKUP_TOKEN` |
| `linkwarden` | `NEXTAUTH_SECRET`, `POSTGRES_PASSWORD`, `MEILI_MASTER_KEY`                                                                                                                                                                        |
| `app`        | `BETTER_AUTH_SECRET`, `LIBRARY_PATH` (map op de host, chown naar 1000:1000)                                                                                                                                                       |
| `docs`       | `TAG` (standaard `latest`)                                                                                                                                                                                                        |

Geheimen genereer je met `openssl rand -base64 32`. De ntfy-tokens maak je zo:

```bash
docker run --rm --entrypoint ntfy binwiederhier/ntfy:v2.38.3 token generate
```

De vier `R2_*`-waarden haal je uit stap 7.

### 5. De stacks starten

In deze volgorde, want Traefik moet eerst en Backrest hangt aan netwerken van Authentik en
Linkwarden:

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

### 6. De eerste accounts

Dit kan je niet in git zetten: wachtwoorden horen daar niet.

- **Authentik**: het admin-account komt uit de bootstrap-variabelen. De blueprints staan in
  `stacks/authentik/blueprints/` en worden bij de eerste start toegepast.
- **Shoka**: de setup-wizard vraagt een account, een bibliotheeknaam en het pad in de
  container (`/library`).
- **Linkwarden**: het eerste account registreren, daarna
  `NEXT_PUBLIC_DISABLE_REGISTRATION` op `"true"` zetten en de container herstarten.

### 7. Back-ups activeren

Een privé-bucket in Cloudflare R2, plus een R2 API-token met _Object Read & Write_ dat enkel
tot die bucket beperkt is. De Account ID, bucketnaam, access key en secret horen in
`stacks/backrest/.env`. Daarna draai je in Backrest één handmatige snapshot om te zien dat de
pre-backup hook werkt, en test je de melding naar `https://ntfy.vanlook.dev/backups`.

### 8. CI/CD voor de docs

De pijplijn zelf is automatisch. Manueel zijn de vijf secrets in de repository-instellingen:

`DEPLOY_HOST`, `DEPLOY_PORT` (2223), `DEPLOY_USER` (`deploy`), `DEPLOY_SSH_KEY` (een eigen
ed25519-sleutel voor CI) en `DEPLOY_KNOWN_HOSTS`. De publieke helft van die sleutel staat in
`/home/deploy/.ssh/authorized_keys`.

### 9. Een update uitrollen

Voor de docs volstaat een push naar `main`. Voor de andere stacks pas je de tag in de
compose-file aan, commit je en draai je op de server `git pull` met `docker compose pull &&
docker compose up -d` in die stack.

### 10. Controleren dat alles werkt

- `docker compose ps` in elke stack: alles moet draaien en de healthchecks moeten groen zijn.
- `status.vanlook.dev` test elke hostname van buitenuit.
- Het `backups`-topic op ntfy: de nachtelijke back-up moet daar een melding achterlaten.

De laatste run van de workflow `docs image` onder _Actions_ hoort ook groen te zijn; daarin
zit de deploy naar de VPS en de controle of de nieuwe versie antwoordt.
