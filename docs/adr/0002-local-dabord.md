# ADR 0002 : cluster local k3d d'abord, VPS à la mi-janvier

- Statut : accepté
- Date : 2027-01-04

## Contexte

Le VPS dédié n'est acheté qu'à la mi-janvier. Le plan démarre le 4 janvier.

## Décision

S1 et S2 tournent sur un cluster k3d (k3s dans Docker) dans WSL, créé par Ansible depuis `infra/k3d/cluster.yaml`. Le code Terraform du VPS est écrit et validé dès S1, appliqué à la mi-janvier.

## Conséquences

- Même distribution (k3s) en local et sur le VPS : les manifests de `gitops/` ne changent pas.
- La migration vers le VPS devient un test de reproductibilité : `terraform apply`, `ansible-playbook site.yml`, ArgoCD repointé sur le même dépôt. Durée mesurée et publiée.
- Pas d'accès public en S1-S2 : acceptable, rien n'est exposé avant S3.
