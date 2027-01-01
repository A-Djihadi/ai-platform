# ai-platform

> **Platform Engineer pour l'IA** : je déploie, sécurise et monitore des applis LLM en production (Kubernetes, GitOps, observabilité, coûts).

Une plateforme de référence, construite en public en 10 semaines (janvier → mars 2027), pour faire tourner des agents LLM comme on fait tourner n'importe quel service critique : déployés en GitOps, derrière une passerelle unique, avec un budget par agent, des traces, des secrets protégés et des evals qui bloquent les régressions.

## Pourquoi

Mettre un agent LLM en démo prend une heure. Le faire tourner en production pose d'autres questions :

- **Coûts** : combien coûte chaque agent, et qui coupe quand il s'emballe ?
- **Fiabilité** : que se passe-t-il quand un fournisseur tombe ?
- **Sécurité** : où sont les clés API, et que contiennent les serveurs MCP qu'on branche ?
- **Qualité** : comment savoir qu'un changement de prompt n'a rien cassé ?

Ce dépôt répond à chacune, brique par brique.

## Architecture cible

```mermaid
flowchart LR
    dev[Dev / push Git] --> ci[CI GitHub Actions<br/>Trivy · mcp-security-scanner · evals]
    ci -->|image + manifests| repo[(Dépôt ai-platform)]
    repo -->|sync| argo[ArgoCD]

    subgraph k3s[Cluster k3s - k3d en local]
        argo --> agents[Agents LLM]
        agents --> gw[LiteLLM<br/>passerelle · clé et budget par agent]
        vault[Vault] -.secrets.-> gw
        vault -.secrets.-> agents
        gw --> lf[Langfuse<br/>traces · coûts]
        gw --> prom[Prometheus]
        prom --> graf[Grafana<br/>latence · erreurs · alertes]
    end

    gw --> anthropic[Anthropic]
    gw --> deepseek[DeepSeek]
```

| Brique | Outil | Rôle |
|---|---|---|
| Socle | k3s, Terraform, Ansible | Cluster reproductible, zéro clic |
| Déploiement | ArgoCD | GitOps : Git est la seule source de vérité |
| Passerelle LLM | LiteLLM | Un point d'entrée, une clé et un budget par agent, bascule de fournisseur |
| Observabilité | Langfuse, Prometheus, Grafana | Traces, coûts en tokens, latence, erreurs |
| Secrets | Vault | Aucune clé API en clair, ni dans Git ni dans les manifests |
| Sécurité CI | Trivy, mcp-security-scanner | Images et serveurs MCP scannés avant déploiement |
| Qualité | Evals de prompts | Un prompt qui régresse bloque le déploiement |

## Roadmap

| Semaine | Dates (2027) | Brique | Statut |
|---|---|---|---|
| S1 | 4 → 10 janv. | Socle : cluster k3d local, reproductible par Ansible | ⏳ |
| S2 | 11 → 17 janv. | GitOps : ArgoCD | ⬜ |
| S3 | 18 → 24 janv. | Passerelle LLM : LiteLLM (Anthropic + DeepSeek) | ⬜ |
| S4 | 25 → 31 janv. | Budgets et quotas par agent, alertes | ⬜ |
| S5 | 1 → 7 févr. | Observabilité : Langfuse + Grafana | ⬜ |
| S6 | 8 → 14 févr. | Secrets : Vault | ⬜ |
| S7 | 15 → 21 févr. | Sécurité CI : Trivy + mcp-security-scanner | ⬜ |
| S8 | 22 → 28 févr. | Evals de prompts dans le pipeline | ⬜ |
| S9 | 1 → 7 mars | Incident simulé + post-mortem | ⬜ |
| S10 | 8 → 14 mars | Bilan : schéma final, coûts réels, leçons | ⬜ |

Chaque brique donne un commit taggé (`s1-socle`, `s2-gitops`…) et une note dans [`docs/posts/`](docs/posts/).

## Arborescence

```
ai-platform/
├── infra/
│   ├── k3d/         # cluster local (S1-S10)
│   ├── terraform/   # serveur Linux optionnel, non appliqué
│   └── ansible/     # poste local (Colima + k3d), serveur optionnel
├── gitops/
│   └── apps/        # manifests et Applications ArgoCD
└── docs/
    ├── adr/         # décisions d'architecture
    └── posts/       # notes de build, une par semaine
```

## Démarrage rapide

Sur un Mac Apple Silicon, avec Homebrew :

```bash
brew install ansible
cd infra/ansible
ansible-playbook -i inventory/local.ini local.yml
kubectl get nodes
```

Tout le plan tourne en local, sans VPS : ce dépôt est une plateforme de démonstration, pas un environnement de production. Le code pour un serveur Linux reste disponible dans [`infra/terraform`](infra/terraform) et `infra/ansible/site.yml`. Choix expliqués dans [`docs/adr`](docs/adr).

## Suivre le build

- LinkedIn (FR) : un post par semaine, le mardi
- X (EN) : notes de build pendant la semaine

## Licence

MIT
