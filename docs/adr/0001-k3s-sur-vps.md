# ADR 0001 : k3s sur un VPS unique

- Statut : accepté
- Date : 2027-01-04

## Contexte

Plateforme de démonstration, budget de quelques euros par mois, 5 à 6 h par semaine. Il faut un vrai Kubernetes (API standard, ArgoCD, Helm) sans le coût ni la charge d'un EKS/GKE.

## Décision

k3s en mono-nœud sur un VPS Linux, provisionné par Terraform et configuré par Ansible. Traefik intégré conservé comme ingress.

## Conséquences

- Coût : un VPS (ordre de grandeur 5 à 10 €/mois).
- Pas de haute disponibilité : assumé, l'incident simulé de S9 portera sur la bascule de fournisseur LLM, pas sur la perte du nœud.
- Tout reste portable vers un cluster managé : manifests et charts standards.
