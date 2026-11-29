# Ansible -- bootstrap of the Oracle A1 host

```bash
# once, on your laptop
ansible-galaxy install -r requirements.yml

# fill in inventory/hosts.yml (ansible_host) first
ansible-inventory --graph
```

## First run against a fresh host

A new instance still listens on port 22, so override the inventory port once:

```bash
ansible-playbook bootstrap.yml -e ansible_port=22 --check --diff    # dry run
ansible-playbook bootstrap.yml -e ansible_port=22
```

After that run SSH listens on **2223** and the inventory value applies. Do not forget the
OCI Security List: allow TCP 2223 and close 22, otherwise the change is invisible from
outside.

## What the run does

Base packages, the timezone pinned to UTC, the `deploy` account with your SSH key **and a generated
recovery password**, SSH hardening as a drop-in, unattended security upgrades, a
fail2ban jail, ufw (SSH on 2223, 80/443 open), `/srv/devops`, the `proxy` Docker network,
and Docker CE with the compose plugin via `geerlingguy.docker`.

## If you lock yourself out

One wrong ufw rule or a typo in the sshd drop-in and you are gone. Three routes, fastest
first.

Compute -> Instances -> your instance -> **Console** tab -> *Create local connection*,
then follow the SSH command it gives you. This bypasses the network entirely, so neither
ufw nor sshd is involved.

Limitation: you land on a login prompt, and an Ubuntu cloud image has **no password** for
`ubuntu` or `deploy`. This route only works because the playbook sets one:

```bash
cat ~/.ansible/secrets/oracle-a1-deploy-recovery.txt   # the run prints this exact path
```

## Prevention (cheaper than recovery)

- The role adds the ufw rules **before** it enables ufw. Never reverse that order.
- The sshd handler runs `sshd -t` before reloading, so an invalid config leaves the old
  session untouched.
- `AllowUsers deploy ubuntu` keeps the image's original account reachable until you have
  proven `deploy` works. Remove that line only after a successful login as `deploy`.
- Test with `--check --diff` and keep a second SSH session open while you change the first.
