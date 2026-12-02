# Wijzigingen

Wat je moet aanpassen voor de meest voorkomende ingrepen. Dit is de tabel die je tijdens
de verdediging wil kunnen aanwijzen.

| Wijziging | Stappen |
|---|---|
| Nieuwe dienst | DNS-record → `stacks/<naam>/compose.yml` met labels → Authentik-blueprint (provider + application) → commit → CI → deploy |
| Domein wijzigen | `stacks/traefik/traefik.yml` (`tls.domains`) → labels per stack → blueprint-redirect-URI → cert ververst zichzelf |
| Poort wijzigen | `ssh_port` in `ansible/group_vars/all.yml` → OCI Security List → `bootstrap.yml` opnieuw |
| Secret roteren | `.env` op de server → `docker compose up -d` → `.env.example` als de sleutelnaam wijzigt |
| Dienst upgraden | tag bumpen in `compose.yml` → CI groen → deploy → Gatus en ntfy controleren |
| Restore | [Restore](restore.md) volgen, met datum in het logboek |

## Waarom de volgorde zo is

DNS eerst, want anders faalt de certificaataanvraag. Blueprint samen met de compose-file,
want een dienst zonder provider is een dienst waar niemand in kan. Commit en CI als laatste
stap, zodat de server nooit iets draait dat niet in git staat.
