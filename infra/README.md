# Infrastructure Collector : Vagrant + VMware, Ansible, Terraform

Cette partie du dépôt crée **un vrai cluster Kubernetes** et y déploie l'application Collector.
Chaque outil a un seul rôle :

| Étape | Outil | Ce qu'il fait |
|---|---|---|
| 1. Machines | **Vagrant + VMware** | Crée 4 VMs Ubuntu 24.04 sur un réseau privé |
| 2. Cluster | **Ansible** | Installe Kubernetes 1.37 (kubeadm) + la plateforme (réseau, entrée HTTPS, certificats) |
| 3. Application | **Terraform** | Déploie Collector (API Spring Boot + front Next.js) de façon sécurisée |

Le même code sert pour **deux environnements** : `lab` (les VMs) et `vps` (un serveur public avec un vrai domaine).

```mermaid
flowchart LR
  subgraph PC["Votre PC (VMware Workstation / Fusion)"]
    subgraph NET["Réseau privé 192.168.56.0/24"]
      ADMIN["admin .5<br/>Ansible, Terraform, kubectl"]
      CP["k8s-cp1 .10<br/>control plane<br/>API, etcd, scheduler"]
      W1["k8s-w1 .11<br/>worker"]
      W2["k8s-w2 .12<br/>worker"]
      LB(("IP MetalLB<br/>.200"))
    end
  end
  ADMIN -- "SSH (Ansible)" --> CP & W1 & W2
  ADMIN -- "API 6443 (Terraform)" --> CP
  USER["Navigateur"] -- "HTTPS" --> LB --> TRAEFIK["Traefik<br/>(Gateway API)"]
  TRAEFIK --> WEB["web (Next.js)"] & SVC["identity, catalog,<br/>order, notification"]
  WEB --> SVC
  SVC --> PG[("PostgreSQL")] & MQ[["RabbitMQ"]]
```

## Ce qui est installé

**Ansible** (`ansible/`, playbook `site.yml`) :

| Rôle | Contenu |
|---|---|
| `common` | paquets, heure (chrony), swap coupé, modules noyau, sysctl |
| `hardening` | SSH par clé seulement, pas de root, mises à jour de sécurité auto ; sur le VPS : pare-feu UFW + fail2ban |
| `containerd` | containerd 2.x, cgroup systemd |
| `kubernetes` | kubelet/kubeadm/kubectl 1.37.4, versions bloquées (`apt-mark hold`) |
| `control_plane` | `kubeadm init` avec **journal d'audit de l'API**, **Secrets chiffrés dans etcd**, profiling coupé, certificats serveur des kubelets |
| `calico` | réseau des pods Calico 3.33 (NetworkPolicies) + Whisker (vue des flux réseau) |
| `worker` | `kubeadm join` (le jeton est effacé après usage) |
| `platform` | metrics-server, stockage local-path, MetalLB (lab), Gateway API 1.7, Traefik 3.8, cert-manager 1.21 + CA interne (lab) |

**Terraform** (`terraform/`) :

| Module | Contenu |
|---|---|
| `collector` | namespace en **Pod Security "restricted"**, quota ; 4 microservices Spring Boot (identity, catalog, order, notification) + front Next.js (non root, disque en lecture seule, capabilities supprimées, seccomp), sondes, HPA, PDB ; **PostgreSQL** (une base + un utilisateur par service) et **RabbitMQ** ; secrets générés (mots de passe, clé JWT RS256) ; **NetworkPolicies** flux par flux ; routes `/api/auth`, `/api/items`, `/api/orders`, `/api/notifications` ; **limite de débit** sur `/api/auth/login` ; en-têtes de sécurité |
| `https-gateway` | Gateway HTTP/HTTPS + certificat cert-manager + redirection HTTP → HTTPS (CA interne ou Let's Encrypt) |
| `monitoring` | Prometheus + Grafana (kube-prometheus-stack), métriques Traefik, Grafana en HTTPS |

## A. Lab sur votre PC (Vagrant + VMware)

### Prérequis

- **VMware Workstation Pro** (Windows/Linux) ou **VMware Fusion** (macOS) : gratuits pour un usage personnel.
- **Vagrant ≥ 2.4**, le plugin `vagrant plugin install vagrant-vmware-desktop`
  et le service **Vagrant VMware Utility** (installeur sur le site HashiCorp).
- **~13 Go de RAM libres** et 4 cœurs. Moins de RAM : baissez `memory` dans `vagrant/settings.yaml`
  et mettez `monitoring_enabled = false` dans Terraform.

Pas besoin d'Ansible ni de Terraform sur votre PC : la VM `admin` les a. Cela marche donc aussi sous Windows.

### Lancer

```bash
cd infra/vagrant
vagrant up                 # ~10 min : crée k8s-cp1, k8s-w1, k8s-w2 puis admin
vagrant ssh admin          # on arrive dans /collector/infra

make cluster               # ~15 min : Kubernetes + plateforme (Ansible)
make deploy                # l'application (Terraform, répondre "yes")
make status
```

Puis ouvrez **https://collector.192.168.56.200.nip.io** (et `https://grafana.192.168.56.200.nip.io`).
Le certificat vient de la CA interne du lab : le navigateur affiche un avertissement, c'est normal.
Mot de passe Grafana : `terraform -chdir=terraform/envs/lab output -raw grafana_admin_password`.
Compte ADMIN de Collector : mettez `admin_email` dans `terraform.tfvars`, puis `terraform -chdir=terraform/envs/lab output -raw admin_password`.

> `nip.io` transforme `x.192.168.56.200.nip.io` en `192.168.56.200` : pas de DNS à configurer.
> Sans Internet, ajoutez `192.168.56.200 collector.192.168.56.200.nip.io` dans le fichier hosts de votre PC.

Si les images GHCR sont privées : copiez `terraform/envs/lab/terraform.tfvars.example`
en `terraform.tfvars` et donnez un jeton GitHub **en lecture seule** (`read:packages`).

## B. VPS avec votre domaine (OuiHeberg, Debian 13, 8 Go)

Cible : `https://collector.cyber-dodo.fr` (et `https://grafana.cyber-dodo.fr`).
Le VPS doit être une **VM KVM** (pas un conteneur LXC/OpenVZ) : Ansible le vérifie avant de commencer.
Les commandes se lancent depuis la VM `admin` (ou tout Linux/macOS/WSL avec Ansible et Terraform).

1. **DNS** : dans la zone `cyber-dodo.fr`, créez deux enregistrements **A** vers l'IP du VPS :
   `collector` et `grafana`. Vérifiez avec `dig +short collector.cyber-dodo.fr`.
2. **Clé SSH** : `ssh-copy-id root@IP_DU_VPS` (une seule fois).
3. **Inventaire** : `cp ansible/inventories/vps/hosts.yml.example ansible/inventories/vps/hosts.yml`,
   mettez l'IP du VPS. Dans `ansible/inventories/vps/group_vars/all.yml`, mettez **votre IP en /32**
   dans `firewall_api_allowed_cidrs` (accès à l'API Kubernetes).
4. **Utilisateur d'admin** : `make bootstrap-vps` crée l'utilisateur `deploy` (sudo, votre clé).
   Après `make cluster`, la connexion root et les mots de passe SSH sont interdits.
5. **Cluster** : `make cluster ENV=vps` (~10 min).
6. **Application** : `cp terraform/envs/vps/terraform.tfvars.example terraform/envs/vps/terraform.tfvars`,
   mettez votre e-mail, puis `make deploy ENV=vps`.
   Gardez `letsencrypt_staging = true` au premier essai (pas de limite de quota), puis passez à `false`
   et relancez `make deploy ENV=vps` pour avoir un certificat reconnu par les navigateurs.

Sur le VPS il n'y a pas de MetalLB : Traefik écoute directement sur les ports 80/443 de la machine.
Le pare-feu n'ouvre que 22, 80 et 443 à tous, et 6443 (API Kubernetes) seulement aux IP autorisées.

## Sécurité (pour la politique de sécurité de la soutenance)

| Couche | Mesure |
|---|---|
| OS | SSH par clé seulement, root interdit, mises à jour de sécurité auto, pare-feu + fail2ban (VPS) |
| Cluster | journal d'audit de l'API (`/var/log/kubernetes/audit/`), Secrets chiffrés dans etcd (secretbox), profiling coupé, certificats kubelet vérifiés, versions bloquées |
| Réseau | NetworkPolicies "tout bloqué sauf" (Calico), HTTPS partout + redirection, HSTS et en-têtes OWASP |
| Données | une base et un utilisateur par service, mots de passe aléatoires générés par Terraform, clé JWT dans un Secret |
| Pods | Pod Security "restricted" : non root, pas d'escalade, capabilities supprimées, seccomp, disque en lecture seule, pas de jeton d'API monté |
| Ressources | requests/limits, ResourceQuota + LimitRange, HPA, PDB |
| Contrôles | `make scan` = benchmark **CIS** avec kube-bench (rapports dans `reports/`) ; Trivy sur l'IaC dans la CI |
| Supervision | Prometheus + Grafana, journaux d'accès Traefik, Whisker (flux réseau Calico) |

## Tests de l'infrastructure (pipeline `.github/workflows/infra.yml`)

1. `ansible-lint` (profil **production**) + vérification de syntaxe des playbooks ;
2. `terraform fmt` + `terraform validate` des 2 environnements ;
3. **Trivy config** : mauvaises configurations de sécurité dans l'IaC ;
4. **Test d'intégration Terraform** (`tests/kwok-e2e.sh`) : un vrai API server Kubernetes (kwok) avec
   Pod Security Admission ; `apply` des environnements lab et vps, pods acceptés et lancés,
   **2e plan vide (pas de dérive)**, puis `destroy`. Ce test a déjà trouvé un vrai bug
   (pods refusés par la politique "restricted").

## Idées de démos (soutenance)

- **NetworkPolicy** : depuis un autre namespace,
  `kubectl run test --rm -it --image=busybox -- wget -qO- -T 3 http://catalog.collector:8080/api/items`
  → bloqué (délai dépassé) ; le front, lui, affiche bien le catalogue. À voir en direct dans Whisker
  (`kubectl -n calico-system port-forward svc/whisker 8081:8081`).
- **Anti force brute** : plus de 10 tentatives de connexion par minute sur `/api/auth/login` → réponse 429 (limite Traefik).
- **Pod Security** : `kubectl -n collector run root --image=nginx` → refusé par Kubernetes.
- **Haute dispo** : `kubectl drain k8s-w1 --ignore-daemonsets` → l'app reste en ligne (PDB + 2 pods).
- **Montée en charge** : générer du trafic et regarder `kubectl -n collector get hpa -w`.
- **Mise à jour sans coupure** : `make deploy` avec un nouveau `image_tag`.
- **Audit** : `sudo tail -f /var/log/kubernetes/audit/audit.log | jq` sur k8s-cp1 pendant un `kubectl delete pod`.
- **Secrets chiffrés** : lire un Secret directement dans etcd → illisible (`k8s:enc:secretbox:v1:...`).

## Commandes utiles

```bash
make help                    # toutes les commandes
make scan                    # rapport CIS kube-bench
make destroy-app             # enlève l'application
make reset-cluster CONFIRM=yes   # détruit le cluster (les VMs restent)
cd vagrant && vagrant destroy -f  # supprime les VMs
```

## Limites connues

- Les playbooks et le Vagrantfile sont contrôlés automatiquement (lint, syntaxe), mais le premier
  `vagrant up` + `make cluster` sur une vraie machine VMware reste à faire par le groupe.
- L'état Terraform est local (`terraform.tfstate`, ignoré par git). Pour travailler à plusieurs
  sur le VPS, utilisez un backend partagé (ex. GitLab Terraform state ou un bucket S3).
- La clé de chiffrement des Secrets est sur le control plane : en vraie production on utiliserait un KMS.
