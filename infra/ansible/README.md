# infra/ansible

Lancer depuis WSL (Ansible ne tourne pas nativement sous Windows).

| Playbook | Cible | Quand |
|---|---|---|
| `local.yml` | Poste WSL : Docker, kubectl, k3d, cluster local | S1-S2 |
| `site.yml` | VPS : durcissement + k3s | À partir de la mi-janvier |

    ansible-playbook -i inventory/local.ini local.yml --ask-become-pass
    ansible-playbook -i inventory/hosts.ini site.yml
