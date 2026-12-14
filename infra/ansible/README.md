# infra/ansible

Configure le VPS et installe k3s.

- `inventory/hosts.ini.example` : copier en `hosts.ini` (ignoré par Git) et adapter
- `site.yml` : durcissement (utilisateur non-root, SSH par clé, ufw, mises à jour auto) puis k3s

Lancer depuis WSL (Ansible ne tourne pas nativement sous Windows) :

    ansible-playbook -i inventory/hosts.ini site.yml
