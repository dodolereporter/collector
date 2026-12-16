# Comparaison GitHub Actions vs GitLab CI (démo Collector)

## Ce que la démo montre

Le même pipeline (tests Spring Boot + Next.js → scans sécurité → build des 2 images → scan des images → publication) écrit dans les deux outils.

## Tableau comparatif

| Critère | GitHub Actions | GitLab CI |
|---|---|---|
| Fichier | `.github/workflows/*.yml` (plusieurs fichiers) | `.gitlab-ci.yml` (un fichier, + `include`) |
| Organisation | jobs + `needs` (graphe) | `stages` (étapes en ordre) + `needs` possible |
| Réutilisation | Marketplace d'actions (très grand choix) | templates GitLab + `extends` / ancres YAML |
| Scans sécurité intégrés | CodeQL (gratuit pour les dépôts publics) ; Dependabot | SAST, Secret Detection gratuits ; Dependency/Container Scanning et tableau de bord sécurité = offre Ultimate |
| Registre d'images | GHCR | GitLab Container Registry intégré |
| Docker dans le pipeline | Docker déjà installé sur le runner | il faut Docker-in-Docker (`services: docker:dind`) |
| Java / Maven | action `setup-java` + cache Maven intégré | image `maven:3.9-eclipse-temurin-21` + cache déclaré à la main |
| Rapports de tests | via artefacts ou actions tierces | rapports JUnit et % de couverture affichés dans les merge requests |
| Runners auto-hébergés | oui | oui (GitLab Runner, très utilisé en entreprise) |
| Auto-hébergement de la plateforme | non (sauf GitHub Enterprise Server, payant) | oui, GitLab CE gratuit sur site |
| Environnements / validation manuelle | `environment` + reviewers obligatoires | `environment` + `when: manual` |
| Quota gratuit (minutes CI) | 2 000 min/mois (dépôts privés), illimité en public | 400 min/mois sur gitlab.com |

## Forces

- **GitHub Actions** : prise en main rapide, énorme Marketplace, Docker prêt à l'emploi, CodeQL très bon.
- **GitLab CI** : plateforme DevSecOps « tout-en-un » (code, CI, registre, sécurité), installable sur site (souveraineté des données), syntaxe par stages lisible.

## Faiblesses / limites

- **GitHub Actions** : risque de chaîne d'approvisionnement via les actions tierces (ex. incident `trivy-action` de mars 2026) ; pas d'installation sur site gratuite ; fonctions sécurité avancées payantes pour les dépôts privés (GitHub Advanced Security).
- **GitLab CI** : Docker-in-Docker plus lourd à configurer ; les meilleurs scanners et le tableau de bord sécurité demandent l'offre Ultimate ; moins de minutes gratuites.

## Recommandation possible pour Collector

À discuter dans le groupe. Piste : GitLab (CE auto-hébergé) si l'entreprise veut garder son code et ses données chez elle ; GitHub Actions si l'équipe veut aller vite et utiliser le cloud.

> À vérifier avant la soutenance : les quotas et les offres changent souvent (voir les pages tarifs de GitHub et GitLab).
