# Collector.shop – microservices + CI/CD DevSecOps

Mini version de **Collector.shop** (vente d'objets de collection entre particuliers), découpée en **microservices** :

| Service | Dossier | Rôle | Base | Événements |
|---|---|---|---|---|
| **identity** | `services/identity` | inscription, connexion, rôles ; crée les jetons JWT (RS256) | `identity` | publie `user.registered` |
| **catalog** | `services/catalog` | articles, catégories, prix | `catalog` | publie `item.published`, écoute `order.paid` |
| **order** | `services/order` | commandes, commission 5 %, paiement simulé | `orders` | publie `order.paid` |
| **notification** | `services/notification` | notifications de chaque utilisateur | `notification` | écoute les 3 événements |
| **web** | `frontend` | site Next.js (rendu serveur) | – | – |

```
navigateur ──► web (Next.js) ──► identity / catalog / order / notification
                                   order ──► catalog            (appel direct HTTP)
identity, catalog, order ──► RabbitMQ (échange "collector.events") ──► catalog, notification
chaque service ──► sa propre base PostgreSQL (aucun service ne lit la base d'un autre)
```

Choix principaux (détails dans [`docs/microservices.md`](docs/microservices.md)) :

- **Spring Boot 4** (Java 21) pour les services, **Next.js 16** pour le front. Pas de Keycloak.
- **Sécurité** : identity signe les jetons JWT avec une clé RSA privée. Les autres services vérifient
  la signature avec la clé publique (`/api/auth/jwks`). Le front garde le jeton dans un cookie `httpOnly`.
- **Bus d'événements** : RabbitMQ, avec file « dead letter » pour les messages en erreur.
- **Une base par service** : 1 serveur PostgreSQL, 1 base + 1 utilisateur par service. Migrations Flyway.

## Pipeline CI/CD

Le même pipeline existe en deux versions :

| Fichier | Outil |
|---|---|
| `.github/workflows/ci.yml` | GitHub Actions (outil principal) |
| `.gitlab-ci.yml` | GitLab CI (pour la comparaison) |

1. **Tests** (un job par service) :
   - chaque microservice : tests unitaires JUnit, tests d'intégration Spring (API HTTP + base H2), couverture JaCoCo ≥ 80 % ;
   - frontend : lint ESLint, tests unitaires, build Next.js.
2. **Sécurité** (en parallèle) :
   - secrets : Gitleaks (+ Secret Detection GitLab) ;
   - dépendances (SCA) : Trivy sur les `pom.xml` et `package-lock.json`, `npm audit` ;
   - code (SAST) : CodeQL Java + JS (GitHub) / Semgrep via le template SAST (GitLab) ;
   - configuration : Trivy `misconfig` sur les Dockerfiles.
3. **Build** : 5 images Docker multi-étapes (utilisateur non-root), scan des images avec Trivy, puis
   **test de bout en bout** (`scripts/e2e.sh`) : toute l'application tourne avec `docker compose`,
   un parcours inscription → vente → achat → notifications traverse tous les services.
4. **Livraison** : publication des images dans le registre, **seulement sur `main`** :
   `ghcr.io/dodolereporter/collector-{identity,catalog,order,notification,web}`.

## Lancer en local

```bash
# Tout lancer avec Docker (PostgreSQL, RabbitMQ, 4 services, front)
docker compose up --build        # front : http://localhost:3000   console RabbitMQ : http://localhost:15672
scripts/e2e.sh                   # parcours complet de bout en bout

# Tests des microservices (sans Docker : base H2 en mémoire)
cd services && ./mvnw verify                 # les 4 services
cd services && ./mvnw -pl order -am verify   # un seul service

# Frontend seul
cd frontend && npm ci && npm run lint && npm test && npm run dev
```

Ports locaux : identity 8081, catalog 8082, order 8083, notification 8084, web 3000.
Compte administrateur de développement : `admin@collector.local` / `admin-dev-only`.

## Scénarios de démo (pour la soutenance)

- **Pipeline vert** : pousser un petit changement, montrer les deux pipelines côte à côte.
- **Test cassé** : passer `COMMISSION_RATE` à `0.06` dans `services/order/.../CommissionService.java` → les tests échouent, rien n'est publié.
- **Couverture trop faible** : ajouter une méthode non testée → JaCoCo bloque sous 80 %.
- **Secret oublié** : ajouter une fausse clé AWS (`AKIA...`) dans un `application.properties` → Gitleaks bloque.
- **Panne d'un service** : `docker compose stop notification`, acheter un objet → l'achat marche quand même ; `docker compose start notification` → les notifications arrivent (messages gardés dans RabbitMQ).
- **Dépendance vulnérable** : ajouter une vieille version de `commons-text` (1.9, faille « Text4Shell ») dans un `pom.xml` de service → Trivy bloque.

## Note sécurité

Trivy est lancé avec l'image Docker **`aquasec/trivy:0.69.3`**, version fixée.
En mars 2026, des versions de Trivy et l'action `trivy-action` ont été piratées (CVE-2026-33634).
Bon exemple d'attaque sur la chaîne d'approvisionnement à citer dans la politique de sécurité :
toujours fixer les versions (idéalement par empreinte SHA) des outils du pipeline.
