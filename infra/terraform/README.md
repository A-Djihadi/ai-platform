# infra/terraform

Provisionne l'infrastructure de base : VPS, firewall, DNS.

S1 : un VPS Ubuntu 24.04, ports ouverts uniquement 22 (SSH, IP restreinte), 80, 443 et 6443 (API k3s, IP restreinte).

Variables sensibles dans `terraform.tfvars` (ignoré par Git). Voir `terraform.tfvars.example`.
