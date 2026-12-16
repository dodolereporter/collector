# Collector – démo CI/CD (GitHub Actions vs GitLab CI)

Mini version de **Collector.shop** (catalogue d'objets + calcul de la commission de 5 %) :

- `backend/` : API **Spring Boot 4** (Java 21, Maven) ;
- `frontend/` : site **Next.js 16** (React 19) qui affiche le catalogue venant de l'API.

Le code est volontairement simple : le sujet de la démo est le **pipeline**, pas l'application.

Le même pipeline existe en deux versions :

| Fichier | Outil |
|---|---|
| `.github/workflows/ci.yml` | GitHub Actions |
| `.gitlab-ci.yml` | GitLab CI |

## Lancer aussi le pipeline GitLab (miroir automatique)

Le workflow `.github/workflows/mirror-gitlab.yml` copie `main` vers GitLab à chaque push.
GitLab lance alors son propre pipeline (`.gitlab-ci.yml`). Configuration, une seule fois :

1. Sur GitLab : créer un projet **vide** (ex. `collector`), puis *Settings > Access tokens* :
   jeton de projet, rôle **Maintainer**, droit **write_repository**.
2. Sur GitHub, *Settings > Secrets and variables > Actions* :
   - onglet **Secrets** : `GITLAB_TOKEN` = le jeton ;
   - onglet **Variables** : `GITLAB_REPO` = `pseudo-gitlab/collector`.
3. Relancer le workflow « Miroir vers GitLab » (onglet Actions).

## Étapes du pipeline (identiques sur les deux outils)

1. **Tests**
   - backend : tests unitaires JUnit (règle de commission), tests d'intégration Spring (API HTTP), couverture JaCoCo ≥ 80 % ;
   - frontend : lint ESLint, tests unitaires, build Next.js.
2. **Sécurité** (en parallèle) :
   - secrets : Gitleaks (+ Secret Detection GitLab) ;
   - dépendances (SCA) : Trivy sur `pom.xml` et `package-lock.json`, `npm audit` ;
   - code (SAST) : CodeQL Java + JS (GitHub) / Semgrep via le template SAST (GitLab) ;
   - configuration : Trivy `misconfig` sur les Dockerfiles.
3. **Build** : 2 images Docker multi-étapes, utilisateur non-root, scan des images avec Trivy, puis smoke test (le front affiche les données de l'API).
4. **Livraison** : publication des images dans le registre (GHCR ou GitLab Registry), **seulement sur `main`**.

## Lancer en local

```bash
# Tout lancer avec Docker
docker compose up --build        # front : http://localhost:3000  API : http://localhost:8080/api/items

# Backend seul
cd backend && ./mvnw verify      # 14 tests + couverture
./mvnw spring-boot:run

# Frontend seul
cd frontend && npm ci && npm run lint && npm test && npm run dev
```

## Scénarios de démo (pour la soutenance)

- **Pipeline vert** : pousser un petit changement, montrer les deux pipelines côte à côte.
- **Test cassé** : passer `COMMISSION_RATE` à `0.06` dans `CommissionService.java` → les tests échouent, rien n'est publié.
- **Couverture trop faible** : ajouter une méthode non testée → JaCoCo bloque sous 80 %.
- **Secret oublié** : ajouter une fausse clé AWS (`AKIA...`) dans `application.properties` → Gitleaks bloque.
- **Dépendance vulnérable** : ajouter une vieille version de `commons-text` (1.9, faille « Text4Shell ») dans le `pom.xml` → Trivy bloque.

## Note sécurité

Trivy est lancé avec l'image Docker **`aquasec/trivy:0.69.3`**, version fixée.
En mars 2026, des versions de Trivy et l'action `trivy-action` ont été piratées (CVE-2026-33634).
Bon exemple d'attaque sur la chaîne d'approvisionnement à citer dans la politique de sécurité :
toujours fixer les versions (idéalement par empreinte SHA) des outils du pipeline.
