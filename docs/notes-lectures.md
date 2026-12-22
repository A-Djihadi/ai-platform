# Notes de lectures

Phase théorie du 14 au 27 décembre 2026. Une lecture = une question, et une réponse que je sais redire à voix haute.

| Date | Lecture | Statut |
|---|---|---|
| 14/12 | [Architecture k3s](https://docs.k3s.io/architecture) | ✅ lu, quiz 7,5/10 |
| 15/12 | [k3d](https://k3d.io) | ✅ lu, corrigé (pas de Rancher, 1 conteneur par nœud) |
| | [Ansible getting started](https://docs.ansible.com/ansible/latest/getting_started/index.html) | à faire |
| | [OpenGitOps](https://opengitops.dev) | à faire |
| | [ArgoCD concepts](https://argo-cd.readthedocs.io/en/stable/core_concepts/) + [app of apps](https://argo-cd.readthedocs.io/en/stable/operator-manual/cluster-bootstrapping/) | à faire |
| | [LiteLLM virtual keys](https://docs.litellm.ai/docs/proxy/virtual_keys) + [budgets](https://docs.litellm.ai/docs/proxy/users) | à faire |
| | [Langfuse](https://langfuse.com/docs) | à faire |
| | [OWASP Top 10 LLM](https://genai.owasp.org/llm-top-10/) | à faire |

---

## 1. Architecture k3s (14/12)

**La question** : qu'est-ce que k3s enlève ou remplace par rapport à un Kubernetes standard ?

**Réponse courte** : k3s est un Kubernetes certifié, compilé en **un seul binaire** (< 100 Mo). Il remplace etcd par **SQLite** par défaut en single-node, embarque containerd, Flannel, CoreDNS, Traefik, ServiceLB, metrics-server et local-path, et retire les drivers cloud/stockage « in-tree » et les fonctions alpha. Résultat : moins de RAM, installation en une commande.

### 1.1 Server et agent : un binaire, deux modes

```
k3s server   → cerveau + bras (l'agent est inclus par défaut)
k3s agent    → bras uniquement, doit rejoindre un server
```

**Analogie Java** : un seul jar Spring Boot lancé avec deux profils (`--spring.profiles.active=api` ou `worker`). Même code, comportement différent.

```mermaid
flowchart TB
  subgraph S["SERVER (le cerveau)"]
    API["API server<br/>tout passe par lui (kubectl)"]
    SCH["Scheduler<br/>choisit le nœud de chaque pod"]
    CTL["Controllers<br/>réconcilient voulu vs réel"]
    DB[("Datastore<br/>SQLite ou etcd")]
  end
  subgraph A["AGENT (les bras)"]
    KL["kubelet<br/>lance / relance les pods"]
    CD["containerd<br/>fait tourner les conteneurs"]
    KP["kube-proxy<br/>règles iptables des Services"]
    FL["Flannel<br/>réseau des pods"]
  end
  A -- "tunnel websocket, port 6443<br/>(l'agent appelle le server)" --> S
```

| Cas | Ça marche ? | Exemple |
|---|---|---|
| Server avec agent intégré | ✅ cas normal single-node | Mon futur VPS |
| Server `--disable-agent` | ✅ pilote, mais ne fait tourner aucun pod | Cerveau dédié |
| Agent sans server | ⚠️ les conteneurs déjà lancés tournent, plus aucun ordre n'arrive | Server en panne |
| 1 server + N agents | ✅ multi-machines classique | 1 VPS cerveau + 3 VPS |

**Pourquoi séparer** : scaler les bras sans multiplier les cerveaux, garder l'état et les secrets sur peu de machines, économiser la RAM (agent ≈ 250 Mo). C'est le découpage d'**EKS** : AWS gère le server (control plane), je gère les nœuds (agents).

### 1.2 k3s est un orchestrateur, pas un wrapper

k3s est **un processus** qui **pilote** les conteneurs. Il ne les contient pas, et il ne se place pas entre l'utilisateur et l'API. C'est **containerd** (lancé par k3s) qui fait vivre les conteneurs.

```
k3s (processus)  ──pilote──►  containerd  ──fait tourner──►  conteneurs (mon API)
       │
       └─ kube-proxy a déjà écrit les règles iptables dans le noyau Linux
```

### 1.3 Ce qui tombe, et quand

| Panne | Mon backend | Ce que je perds |
|---|---|---|
| Un conteneur crashe | ✅ le **kubelet** le redémarre sur place | rien |
| Un pod disparaît | ✅ le **controller** voit « 1 sur 2 » et en recrée un | rien |
| Le **processus** k3s plante | ✅ l'API **répond toujours** (conteneurs + règles iptables restent) | auto-réparation, déploiements, `kubectl` |
| La **machine** meurt | ❌ tout tombe (single-node) | tout, d'où Terraform + Ansible pour recréer vite |

**Deux niveaux d'auto-réparation** : kubelet (conteneur, sur le nœud) puis controller (pod, depuis le server).

### 1.4 Datastore et quorum etcd

| Mode | Stockage | Quand |
|---|---|---|
| 1 server | SQLite intégré | Labo, VPS unique (**mon cas**) |
| HA intégrée | etcd sur 3 servers (impair) | Prod sans base externe |
| HA externe | MySQL / Postgres | Base gérée existante |

etcd écrit à la **majorité** (plus de la moitié des voix) :

| Servers | Majorité | Pannes tolérées |
|---|---|---|
| 1 | 1 | 0 |
| 2 | 2 | **0** (pas mieux qu'1, juste plus cher) |
| 3 | 2 | 1 |
| 5 | 3 | 2 |

### 1.5 Comment un agent rejoint le cluster

```
agent ──(URL du server + token)──► server:6443
      ◄──── tunnel websocket ouvert ────
      le server parle ensuite au kubelet via ce tunnel
```

- **Token** : prouve que l'agent a le droit d'entrer (`/var/lib/rancher/k3s/server/node-token`).
- **Mot de passe de nœud** : généré au premier démarrage, empêche l'usurpation d'un nœud.
- **Pourquoi l'agent initie** : le server n'a pas besoin de connaître l'adresse de l'agent, l'agent peut être derrière un NAT, et seul le port 6443 du server est ouvert.

### 1.6 Déployer mon API Java, de A à Z

Deux objets : un **Deployment** (« 2 replicas de mon image », `replicas` est un *champ*, pas un objet) et un **Service** (adresse stable **et** répartition du trafic ; il ne lance rien, il route).

```yaml
apiVersion: apps/v1
kind: Deployment
metadata: { name: api }
spec:
  replicas: 2
  selector: { matchLabels: { app: api } }
  template:
    metadata: { labels: { app: api } }
    spec:
      containers:
      - name: api
        image: ghcr.io/a-djihadi/api:1.0
        ports: [{ containerPort: 8080 }]
---
apiVersion: v1
kind: Service
metadata: { name: api }
spec:
  selector: { app: api }
  ports: [{ port: 80, targetPort: 8080 }]
```

```bash
docker build -t ghcr.io/a-djihadi/api:1.0 . && docker push ghcr.io/a-djihadi/api:1.0  # PC
curl -sfL https://get.k3s.io | sh -      # VPS : server + agent inclus
kubectl apply -f api.yaml                # l'état voulu
kubectl get pods && kubectl get svc api  # rien d'autre à lancer
```

```mermaid
flowchart LR
  U[Utilisateur] --> SVC["Service api<br/>adresse stable"]
  SVC --> P1["Pod 1<br/>Spring Boot :8080"]
  SVC --> P2["Pod 2<br/>Spring Boot :8080"]
  K["k3s server<br/>« je veux 2 pods » (SQLite)"] -. crée / relance .-> P1
  K -. crée / relance .-> P2
```

**Piège** : l'image doit être dans un **registry** (ghcr.io…). Une image restée sur mon PC → pod en `ImagePullBackOff`. Autres causes : mauvais tag/nom, registry privé sans secret.

k3s est un service systemd : au reboot du VPS, il redémarre et relance les pods tout seul.

### 1.7 `kubectl apply` vs `kubectl create`

`kubectl` ne fait rien lui-même : il envoie le YAML à l'**API server**. Je dis **quoi**, jamais **comment**.

| | `create` (impératif) | `apply` (déclaratif) |
|---|---|---|
| Objet absent | ✅ crée | ✅ crée |
| Objet déjà là | ❌ `AlreadyExists` | ✅ applique la différence (rien si identique) |
| Rejouable | Non | Oui, idempotent |
| GitOps / ArgoCD | Non | Oui |

Pas de doublon avec `create` : deux objets du même type ne peuvent pas avoir le même nom dans un namespace.

**À quoi sert `create`** : tests jetables, et surtout **générer un squelette YAML** :

```bash
kubectl create deployment api --image=ghcr.io/a-djihadi/api:1.0 --replicas=2 \
  --dry-run=client -o yaml > api.yaml
kubectl explain deployment.spec --recursive   # tous les champs possibles
```

Règle : `create` pour générer ou tester, `apply` pour tout ce qui compte. Dès S2, plus d'`apply` à la main : `git push` et ArgoCD applique.

### 1.8 Manifest, Helm chart, template XLR

```
Manifest YAML  → l'état voulu, en dur (apiVersion, kind, metadata, spec)
     ▲ généré par
Helm chart     → manifests « à trous » + values.yaml (helm template = son dry-run)
     ▲ déclenché par
XLR template   → orchestre une release (étapes, validations, envs), ne décrit pas le cluster
```

À la fin, Kubernetes ne reçoit **que des manifests**. Dans ai-platform : mes apps en manifests (ou Kustomize), les briques tierces (LiteLLM, Langfuse, Grafana, Vault) en charts Helm. ArgoCD déploie les deux.

### 1.9 Quiz du 14/12 : 7,5/10 (cible 8)

Justes : 1, 2, 3, 6, 8, 9. Moitié : 5. À retravailler : **4, 7, 10**.

**Q4. `apply` deux fois, `create` deux fois ?**
`apply` : la 2e fois ne change rien (différence vide). `create` : la 2e fois **échoue** avec `AlreadyExists`. Pas de doublon de pods.

**Q7. Le processus k3s plante, l'API répond-elle ?**
**Oui.** Les conteneurs tournent (containerd) et les règles iptables de kube-proxy restent dans le noyau. Je perds l'auto-réparation, les déploiements et `kubectl`. k3s est un orchestrateur, pas un wrapper.

**Q10. « Pourquoi k3s sur un seul VPS, et comment passer en prod ? »**
> « Single-node par choix : c'est un labo à coût minimal, et j'assume qu'il n'y a pas de haute dispo. Tout est en code (Terraform, Ansible, ArgoCD), donc je recrée le cluster en X minutes. Pour la prod, je passerais à 3 servers etcd ou à un EKS managé, et mes manifests ne changeraient pas : seule la cible d'ArgoCD change. »

Le X se mesure en S1 (preuve de reproductibilité).

---

## 2. k3d

**La question** : pourquoi k3d en local, et en quoi il diffère de k3s sur un VPS ?

**Réponse courte** : k3d est un petit outil en ligne de commande qui lance **k3s dans des conteneurs Docker**, un conteneur par nœud. Le k3s à l'intérieur est le même que sur le VPS, donc mêmes manifests et même `kubectl`. Ce qui change : les nœuds sont des conteneurs sur ma machine, pas des machines, et tout se recrée en quelques secondes.

### 2.1 Ce que k3d crée vraiment

```mermaid
flowchart TB
  subgraph PC["WSL : une seule machine, Docker"]
    LB["k3d-ai-platform-serverlb<br/>load balancer (nginx)<br/>localhost:8080 → 80"]
    S["k3d-ai-platform-server-0<br/>conteneur = nœud k3s server"]
    A["k3d-ai-platform-agent-0<br/>conteneur = nœud k3s agent"]
    LB --> S
    LB --> A
    A -- "6443" --> S
  end
  K["kubectl<br/>(kubeconfig écrit par k3d)"] -- "API via le load balancer" --> LB
```

- **Un conteneur par nœud** : image `rancher/k3s`, qui fait tourner le même binaire k3s qu'au chapitre 1.
- **Un load balancer** (`serverlb`) : publie les ports vers ma machine (`8080:80` dans `infra/k3d/cluster.yaml`) et sert l'API.
- **Un réseau Docker** dédié, et le **kubeconfig** mis à jour automatiquement.
- Les pods tournent **dans** le conteneur du nœud (containerd dans Docker).

### 2.2 Correction de ma première compréhension

> « k3d est un wrapper de k3s qui embarque k3s et Rancher dans un conteneur »

- ✅ **Wrapper : oui**, ici c'est juste. k3d ne fait qu'enrober k3s et Docker pour créer et détruire des clusters. (k3s, lui, n'est pas un wrapper autour de mes apps : c'est un orchestrateur.)
- ❌ **Pas de Rancher.** Rancher est un produit à part (une console de gestion multi-clusters). Le nom vient de l'image `rancher/k3s`, publiée par l'éditeur de k3s.
- ❌ **Pas « un » conteneur** : un conteneur **par nœud**, plus le load balancer. `servers: 1, agents: 1` = 3 conteneurs.

### 2.3 k3d en local vs k3s sur le VPS

| | k3d (S1-S2) | k3s sur VPS (mi-janvier) |
|---|---|---|
| Un nœud c'est | un conteneur Docker | une machine (systemd) |
| Installation | `k3d cluster create --config` | `curl -sfL https://get.k3s.io \| sh -` |
| Multi-nœuds | simulé sur une machine, aucune vraie HA | vraies machines possibles |
| Accès HTTP | `localhost:8080` via le load balancer | IP publique, ports 80/443 |
| Recréer de zéro | quelques secondes | Terraform + Ansible, quelques minutes |
| Images locales | `k3d image import` ou registry | registry obligatoire |
| Coût | 0 € | prix du VPS |

**Pourquoi k3d en local** : même k3s que la cible, gratuit, jetable, et je peux casser sans risque. Ce que j'apprends en S1-S2 (manifests, ArgoCD) se rejoue tel quel sur le VPS : seule la cible change.

**Limite à assumer** : 2 nœuds k3d sur un PC ne prouvent rien sur la résilience. Si le PC ou Docker s'arrête, tout s'arrête.

### 2.4 Commandes utiles

```bash
k3d cluster create --config infra/k3d/cluster.yaml
k3d cluster list
docker ps --format '{{.Names}}'          # server-0, agent-0, serverlb
k3d image import monimage:dev -c ai-platform   # image locale sans registry
k3d cluster stop ai-platform && k3d cluster start ai-platform
k3d cluster delete ai-platform
```

### 2.5 En une image, et dans mon expérience

**Comme à un enfant** : une maquette en Lego avec le vrai moteur (k3s), dans des boîtes (conteneurs Docker), sur la table. Cassée et reconstruite en 30 secondes.

**Dans mon expérience** : c'est le Testcontainers / H2 de Kubernetes (un environnement jetable qui naît et meurt avec le test), ou le docker-compose du monde Kubernetes. En CI : à chaque PR, GitHub Actions crée un cluster k3d, déploie les manifests ou le chart, lance les tests e2e, puis détruit tout. Ça remplace le namespace de dev partagé et le « on verra en recette ».

| Points forts | Points faibles |
|---|---|
| Cluster en 20-30 s, détruit en 5 s | Aucune vraie HA, une seule machine |
| Gratuit, isolé, jetable | Consomme la RAM du PC |
| Multi-nœuds simulé | Ports à mapper via le load balancer |
| Config déclarative rejouable | k3s ≠ EKS (Traefik, local-path, ServiceLB) |
| Idéal en CI | Volumes perdus au `cluster delete` |
| Même k3s que le VPS | Aucune mesure de perf réaliste |

### 2.5 bis Points clés : tout ce que le quiz teste

**1. Qui fait quoi : des conteneurs dans des conteneurs**

```
toi ── k3d cluster create ──► k3d (programme CLI, s'arrête une fois le cluster créé)
                                 │ demande à
                                 ▼
                              Docker (dans WSL)
                    ┌────────────┼────────────────┐
                    ▼            ▼                ▼
             [serverlb]     [server-0]        [agent-0]      ← 3 conteneurs Docker
              nginx         k3s server        k3s agent
                            └ containerd      └ containerd   ← un containerd PAR nœud
                               └ pod api-1       └ pod api-2  ← tes pods, À L'INTÉRIEUR
```

- k3d ne tourne pas en continu et n'a pas de conteneur à lui. C'est un outil comme `terraform` : il crée, puis rend la main.
- Ce qui fait vivre tes pods, c'est le **containerd de chaque nœud**, exactement comme sur le VPS. La seule différence : le « nœud » est un conteneur au lieu d'une machine.

**2. Le chemin d'une requête `localhost:8080`**

```
navigateur → localhost:8080
  → Docker publie 8080 du PC vers le port 80 du conteneur serverlb
  → serverlb (nginx) renvoie vers le port 80 d'un nœud (server-0 ou agent-0)
  → Traefik (l'Ingress controller fourni par k3s) lit la règle Ingress
  → Service « api » (règles iptables écrites par kube-proxy)
  → un des pods api
```

Deux couches réseau s'empilent : **Docker** (PC → conteneurs) puis **Kubernetes** (nœud → pod). C'est le `ports: 8080:80` de `cluster.yaml` qui relie les deux.

**3. Les images : deux magasins séparés**

```
Docker du PC :        api:dev ✅         (docker build l'y a mis)
containerd server-0 : api:dev ❌  ──►  ImagePullBackOff
containerd agent-0  : api:dev ❌
```

Chaque nœud a **son propre stock d'images**. Deux façons de lui donner la tienne :
- `k3d image import api:dev -c ai-platform` : copie l'image dans chaque nœud. Rapide, local uniquement.
- La pousser dans un **registry** (ghcr.io, ou un registry local créé par k3d) : c'est la seule voie sur le VPS.

**4. Le cycle de vie**

| Commande | Les conteneurs | L'état du cluster (déploiements, données) |
|---|---|---|
| `k3d cluster stop` / Docker arrêté | arrêtés | conservé |
| `k3d cluster start` | relancés | revient tel quel |
| `k3d cluster delete` | supprimés | **perdu**, on recrée depuis le code |

**5. Même manifest, briques différentes**

Le manifest est du Kubernetes standard : la même forme sur k3d, le VPS et EKS. Ce qui change, ce sont les **briques fournies par la plateforme**, que tes manifests citent :

| Ton manifest demande | k3s (k3d et VPS) fournit | EKS fournit |
|---|---|---|
| un Ingress | Traefik | AWS Load Balancer Controller (ALB) |
| un volume (PVC) | local-path (disque du nœud) | EBS (gp3) |
| un Service `LoadBalancer` | ServiceLB | NLB AWS |
| des droits cloud | rien | IAM / IRSA |

Donc : k3d → VPS, tout est identique. k3d → EKS, il faut adapter `ingressClassName`, `storageClassName` et les annotations.

**6. Simuler n'est pas prouver**

```
« 3 nœuds » k3d = 3 conteneurs ─┐
                                ├─ 1 seul PC, 1 seul Docker → s'il tombe, tout tombe
1 seul server = 1 seul cerveau ─┘
```

k3d teste qu'un manifest **se déploie** sur plusieurs nœuds (scheduling, affinités). Il ne prouve ni la haute dispo, ni les performances.

**7. k3d, kind ou minikube : copier la cible**

| | k3d | kind | minikube |
|---|---|---|---|
| Fait tourner | k3s dans Docker | Kubernetes standard dans Docker | Kubernetes dans une VM ou Docker |
| Multi-nœuds | oui, rapide | oui | possible, peu utilisé |
| Légèreté | la plus légère | moyenne | la plus lourde |
| À choisir si la cible est | **k3s (ton VPS)** | EKS, GKE, AKS | pour apprendre (addons en un clic) |

Règle : **le cluster local doit ressembler à la cible**, pour que « ça marche chez moi » veuille dire « ça marchera en prod ».

**8. Pourquoi ne pas développer sur le VPS**

```
PC (k3d) : je casse, je teste ──► git push ──► ArgoCD ──► VPS (prod)
   jetable, 0 €, 30 s                            ne reçoit que du validé
```

C'est le même découpage que dev / recette / prod en ESN. Développer sur le VPS, c'est tester en prod.

**9. k3d dans une CI**

```
PR ouverte → GitHub Actions : k3d cluster create
          → kubectl apply / helm install → tests e2e
          → k3d cluster delete → PR verte ou rouge
```

Comme Testcontainers pour une base : un cluster neuf par PR, détruit après. Il remplace le namespace de dev partagé où tout le monde se marche dessus.

### 2.6 Quiz k3d du 15/12 : 3,5/10 (cible 8), à refaire

**Q1 · Combien de conteneurs ?** 3 : `server-0` (k3s server), `agent-0` (k3s agent), `serverlb` (load balancer). k3d n'a **pas de conteneur à lui** : c'est un programme en ligne de commande qui crée les conteneurs, puis s'arrête.

**Q2 · Qui fait tourner mes pods ?** Pas k3d. Le **containerd** qui tourne **dans le conteneur du nœud** (server-0 ou agent-0). Des conteneurs dans des conteneurs.

**Q3 · Chemin de `localhost:8080`** :
```
localhost:8080 → Docker (port mappé) → serverlb → port 80 d'un nœud
→ Traefik (Ingress) → Service (règles kube-proxy) → pod
```

**Q4 · `api:dev` en ImagePullBackOff** : l'image est dans le Docker du PC, mais chaque nœud a **son propre containerd**, qui ne la voit pas. Solution 1 : `k3d image import api:dev -c ai-platform`. Solution 2 : la pousser dans un registry (k3d peut en créer un local).

**Q5 · Docker arrêté** : juste. Les conteneurs-nœuds s'arrêtent, donc tout s'arrête. Au redémarrage, `k3d cluster start` : l'état revient, tant que je n'ai pas fait `cluster delete`.

**Q6 · Pourquoi ça marche sur le VPS mais pas forcément sur EKS** : le manifest a **exactement la même forme** partout (API Kubernetes standard, k3s est certifié CNCF). Ce qui change, ce sont les **briques autour** :

| Brique | k3d / VPS (k3s) | EKS |
|---|---|---|
| Ingress | Traefik | AWS Load Balancer Controller (ALB) |
| Stockage | local-path | EBS (gp3) |
| Service LoadBalancer | ServiceLB | NLB AWS |
| Droits | aucun | IAM / IRSA |

Le VPS fait tourner **le même k3s** que k3d : mêmes briques, donc mêmes résultats.

**Q7 · « 3 nœuds k3d = HA »** : non. Les 3 nœuds sont des conteneurs **sur la même machine** : si le PC ou Docker tombe, tout tombe. Et avec 1 seul server, le cerveau reste unique. k3d simule une topologie, il ne prouve pas la résilience.

**Q8 · k3d en CI** : un cluster éphémère par PR pour les tests e2e. Il remplace l'environnement de dev partagé de l'ESN et détecte un manifest cassé avant la recette.

**Q9 · Pourquoi k3d plutôt que kind ou minikube**

| Outil | Ce qu'il fait tourner | Quand le choisir |
|---|---|---|
| **k3d** | k3s dans Docker | La cible est k3s (**mon VPS**) |
| kind | Kubernetes standard dans Docker | La cible est EKS/GKE, tests du projet Kubernetes |
| minikube | Kubernetes dans une VM ou Docker, surtout 1 nœud | Apprendre, addons en un clic |

Règle : **le cluster local doit ressembler à la cible.** Ma cible est k3s, donc k3d, et il est aussi le plus léger et le plus rapide.

**Q10 · « Pourquoi ne pas développer directement sur le VPS ? »**
> « Le VPS, c'est ma prod : je n'y teste pas ce qui peut casser. En local avec k3d, je recrée le cluster en 30 secondes, gratuitement, et je valide mes manifests avant de pousser. Le VPS ne reçoit que ce qui est passé par Git et ArgoCD, exactement comme en entreprise avec dev, recette, prod. »
