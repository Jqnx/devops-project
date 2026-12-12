# Architecture Decision Records

Elke beslissing die je later zou kunnen betwisten, staat hier met de afweging erbij.

| ADR | Onderwerp | Status |
|---|---|---|
| ADR-001 | Traefik als reverse proxy, met DNS-01 via Cloudflare | _te schrijven_ |
| ADR-002 | Authentik met blueprints in plaats van UI-configuratie | _te schrijven_ |
| ADR-003 | ntfy met router-split: UI achter SSO, API op token | _te schrijven_ |
| ADR-004 | Back-upstrategie: Backrest als scheduler en UI, restic naar R2, dump-dan-kopiëren | _te schrijven_ |
| ADR-005 | Geen publieke SSH-poort in de Security List voor IPv4-scanners, wel key-only | _te schrijven_ |

## Sjabloon

```markdown
## Context
Welk probleem moest opgelost worden?

## Beslissing
Wat is er gekozen?

## Gevolgen
Wat wordt makkelijker, wat wordt moeilijker, en wat zou er moeten veranderen
om deze beslissing terug te draaien?
```
