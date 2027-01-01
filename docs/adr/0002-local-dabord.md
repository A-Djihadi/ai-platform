# ADR 0002 : tout le plan en local sur k3d, sans VPS

- Statut : accepté
- Date : 2027-01-04
- Remplace la cible d'hébergement de l'[ADR 0001](0001-k3s-sur-vps.md) ; le choix de k3s reste valable.

## Contexte

Le poste de développement est un Mac Apple Silicon (24 Go de RAM). Il suffit pour démarrer la plateforme, sans louer ni administrer un serveur.

## Décision

S1 à S10 tournent sur un cluster k3d (k3s dans Docker), dans une VM Colima, créé par Ansible (`infra/ansible/local.yml`) depuis `infra/k3d/cluster.yaml`. Aucun VPS n'est prévu. Le code Terraform et `site.yml` restent dans le dépôt, validés mais non appliqués.

## Conséquences

- Coût d'hébergement nul, cluster jetable et recréé par une commande.
- k3d lance du vrai k3s : les manifests de `gitops/` restent portables vers un serveur Linux.
- Pas d'accès public, de TLS réel ni de disponibilité continue : la démo passe par des captures, des vidéos et un dépôt reproductible. Ce n'est pas de la production et le dépôt doit le dire.
- Mémoire limitée à celle de la VM (12 Go) : Langfuse (S5) est le point à surveiller.
- Images arm64 ou multi-arch à privilégier.
