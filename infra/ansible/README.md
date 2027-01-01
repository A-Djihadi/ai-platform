# infra/ansible

| Playbook | Cible | Quand |
|---|---|---|
| `local.yml` | Mac Apple Silicon : outils Homebrew, Colima, cluster k3d | Tout le plan (S1-S10) |
| `site.yml` | Serveur Linux : durcissement + k3s | Optionnel, non appliqué (voir [ADR 0002](../../docs/adr/0002-local-dabord.md)) |

Prérequis : Homebrew, puis `brew install ansible`.

    ansible-playbook -i inventory/local.ini local.yml
    ansible-playbook -i inventory/hosts.ini site.yml
