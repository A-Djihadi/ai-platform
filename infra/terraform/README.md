# infra/terraform

Provisionne le VPS (Hetzner Cloud) : serveur, clé SSH, firewall (22 et 6443 restreints à ton IP, 80/443 ouverts).

- S1 : code écrit et validé (`terraform init -backend=false && terraform validate`), pas encore appliqué.
- Mi-janvier : `terraform apply` crée le VPS, puis `infra/ansible/site.yml` installe k3s.

Secrets dans `terraform.tfvars` (ignoré par Git), voir `terraform.tfvars.example`.
