# ntfy

## Algemeen doel

ntfy is een meldingsdienst met een HTTP-API. Je stuurt een `POST` naar een topic en
iedereen die dat topic volgt krijgt het bericht binnen, in de app, in de browser of als
pushmelding. Het is expres simpel: je hebt geen clientbibliotheek nodig, een `curl` volstaat
om iets te publiceren.

## Motivatie

Ik wilde meldingen krijgen van dingen die ik zelf niet zie. Of de nachtelijke back-up gelukt
is bijvoorbeeld, of een dienst plat ligt.

Mijn eerste keuze was Gotify. Dat is makkelijk op te zetten, heeft een nette webapp en is
goed gedocumenteerd. Ik ben toch naar ntfy gegaan omdat je de hele auth-configuratie in één
`server.yml` kan zetten: gebruikers, topics en ACL's. Bij Gotify staan gebruikers en
applicaties in de database, dus die maak je in de UI of via de API aan, en dan staan ze niet
in git. Voor deze opdracht vond ik "de toegangsregels staan in de repository" belangrijker
dan een mooiere UI.

Wat ik er zelf aan heb: elk script dat iets belangrijks doet, eindigt met één `curl`. Geen
client, geen SDK.

## Technische opmerkingen

### Twee routers

Een back-upscript kan geen SSO-redirect doorlopen. Daarom is de API gesplitst van de UI:

| Router     | Matcht                                          | Beveiliging            |
| ---------- | ----------------------------------------------- | ---------------------- |
| `ntfy-api` | `POST`/`PUT`, `/v1/*`, `/<topic>/{sse,ws,json}` | ntfy-token + ACL       |
| `ntfy-ui`  | al de rest (de webapp)                          | Authentik forward-auth |

`auth-default-access: deny-all` zorgt dat anoniem verkeer op beide paden een 403 krijgt.
De tokens zijn gescheiden per taak. `backup` en `gatus` hebben `wo`, dus ze mogen publiceren
maar niet lezen. Een gecompromitteerd script kan zo je historiek niet doorbladeren. De
publish-tokens staan in `.env`.

### Waarom Gatus naar `http://ntfy:80` stuurt

De alerting-URL van Gatus is de interne containernaam en niet de publieke hostname. Als
Traefik of het certificaat stuk is, moet de monitoring dat nog kunnen melden. De monitors
zelf gebruiken wel de publieke hostnames, want die moeten het volledige pad testen.
