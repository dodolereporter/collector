# Collector – démo CI/CD (GitHub Actions vs GitLab CI)

Petite API Node.js de **Collector.shop** (catalogue d'objets + calcul de la commission de 5 %).
Le code est volontairement simple : le sujet de la démo est le **pipeline**, pas l'application.

Le même pipeline existe en deux versions :

| Fichier | Outil |
|---|---|
| `.github/workflows/ci.yml` | GitHub Actions |
| `.gitlab-ci.yml` | GitLab CI |

## Étapes du pipeline (identiques sur les deux outils)

1. **Qualité** : lint ESLint.
2. **Tests** : tests unitaires (règle de commission), tests d'intégration (API HTTP), couverture ≥ 80 %.
3. **Sécurité** (en parallèle) :
   - secrets : Gitleaks (+ Secret Detection GitLab) ;
   - dépendances (SCA) : `npm audit` + Trivy `fs` ;
   - code (SAST) : CodeQL (GitHub) / Semgrep via template SAST (GitLab) ;
   - configuration (IaC) : Trivy `misconfig` sur le Dockerfile.
4. **Build** : image Docker multi-étapes, utilisateur non-root, puis scan de l'image avec Trivy et smoke test (`/health`).
5. **Livraison** : publication de l'image dans le registre (GHCR ou GitLab Registry), **seulement sur `main`**.

## Lancer en local

```bash
npm ci
npm run lint
npm test               # 12 tests
npm run test:coverage  # couverture
npm start              # http://localhost:3000/health
docker build -t collector-api . && docker run -p 3000:3000 collector-api
```

## Scénarios de démo (pour la soutenance)

- **Pipeline vert** : pousser un petit changement, montrer les deux pipelines côte à côte.
- **Test cassé** : passer `COMMISSION_RATE` à `0.06` dans `src/commission.js` → les tests échouent, rien n'est publié.
- **Secret oublié** : ajouter `const key = "AKIA..."` (fausse clé AWS) → Gitleaks bloque le pipeline.
- **Dépendance vulnérable** : `npm install lodash@4.17.15` → `npm audit` et Trivy bloquent.

## Note sécurité

Trivy est lancé avec l'image Docker **`aquasec/trivy:0.69.3`**, version fixée.
En mars 2026, des versions de Trivy et l'action `trivy-action` ont été piratées (CVE-2026-33634).
Bon exemple d'attaque sur la chaîne d'approvisionnement à citer dans la politique de sécurité :
toujours fixer les versions (idéalement par empreinte SHA) des outils du pipeline.
