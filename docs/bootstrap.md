# De host inrichten

De Oracle-instance begint als een kale Ubuntu-image. Eén playbook maakt er een geharde host
van: Docker, firewall, SSH-hardening, fail2ban, de account `deploy` en de mappenstructuur.
Alles wat ik daarna doe, gebeurt in containers.

```bash
cd ansible
ansible-galaxy install -r requirements.yml   # eenmalig: geerlingguy.docker
$EDITOR inventory/hosts.yml                  # vul ansible_host in
ansible-inventory --graph
```

## Eerste run tegen een verse host

Een nieuwe instance luistert nog op poort 22. Daarom override je de poort uit de inventory
één keer:

```bash
ansible-playbook bootstrap.yml -e ansible_port=22 --check --diff    # dry-run
ansible-playbook bootstrap.yml -e ansible_port=22
```

Daarna luistert SSH op 2223 en geldt de waarde uit de inventory. Vergeet de OCI Security List
niet: TCP 2223 openzetten en 22 sluiten, anders merk je van buiten niets van de wijziging.

## Wat de run doet

Basispakketten installeren, de tijdzone op UTC zetten, de account `deploy` aanmaken met mijn
SSH-sleutel en een gegenereerd recovery-wachtwoord. Daarnaast SSH-hardening als drop-in,
unattended security upgrades, een fail2ban-jail, ufw (SSH op 2223, 80 en 443 open),
`/srv/devops`, het `proxy`-netwerk en Docker CE met de compose-plugin via
`geerlingguy.docker`.

De playbook herstart de host op het einde als `/var/run/reboot-required` bestaat. Dat doet hij
alleen wanneer `ansible_port == ssh_port`, anders slaat hij zijn eigen verbinding dood.

## Buitengesloten geraakt

Eén verkeerde ufw-regel of een typfout in de sshd-drop-in en je bent weg. De console is de
eerste optie, want die omzeilt het netwerk volledig.

Compute → Instances → je instance → tab **Console** → _Create local connection_, en volg het
SSH-commando dat je krijgt. Noch ufw noch sshd zit in dat pad.

De beperking is dat je op een loginprompt komt, en een Ubuntu cloud-image heeft geen
wachtwoord voor `ubuntu` of `deploy`. Deze route werkt alleen omdat het playbook er een zet:

```bash
cat ~/.ansible/secrets/oracle-a1-deploy-recovery.txt   # de run print exact dit pad
```

Dit bestand bestaat dan enkel op de host machine waar het playbook op wordt uitgevoerd.
