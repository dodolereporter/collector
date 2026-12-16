# Architecture microservices de Collector

Ce document suit le schéma d'architecture physique V1 (services séparés, une base par service,
bus d'événements). Pour un projet étudiant, on garde **4 services clés**. Les autres blocs du schéma
(profils, messagerie, contrôle des articles, fraude, recommandations, publicité) sont des évolutions.

## Services et API

Toutes les réponses d'erreur suivent le format standard *Problem Details* (RFC 9457).

| Service | Méthode et chemin | Accès | Rôle |
|---|---|---|---|
| identity | `POST /api/auth/register` | public | créer un compte (mot de passe haché BCrypt) |
| identity | `POST /api/auth/login` | public | obtenir un jeton JWT (2 h) |
| identity | `GET /api/auth/me` | jeton | mon compte |
| identity | `GET /api/auth/jwks` | public | clé publique (vérification des jetons) |
| catalog | `GET /api/items?category=` | public | articles en vente |
| catalog | `GET /api/items/{id}` | public | un article (avec son statut) |
| catalog | `POST /api/items` | jeton | mettre un article en vente |
| catalog | `DELETE /api/items/{id}` | vendeur ou ADMIN | retirer un article (modération) |
| order | `POST /api/orders/quote` | public | calcul de la commission (5 %) |
| order | `POST /api/orders` | jeton | acheter un article |
| order | `GET /api/orders` | jeton | mes achats |
| notification | `GET /api/notifications` | jeton | mes notifications |

Chaque service expose aussi `/actuator/health/liveness` et `/actuator/health/readiness` (sondes Kubernetes).

## Communication

- **Synchrone (HTTP)** : seulement `order → catalog` (lire le prix et le statut avant l'achat).
  Délais courts (2 s / 5 s) : si le catalogue ne répond pas, la commande échoue vite (503).
- **Asynchrone (RabbitMQ)** : échange `collector.events` (type *topic*).

| Événement | Publié par | Écouté par | Effet |
|---|---|---|---|
| `user.registered` | identity | notification | message de bienvenue |
| `item.published` | catalog | notification | « votre article est en ligne » |
| `order.paid` | order | catalog, notification | article « vendu » ; messages acheteur et vendeur |

Chaque service consommateur a ses propres files (`catalog.order-paid`, `notification.*`).
Un message en erreur est réessayé 3 fois, puis part dans une file `*.dlq` (échange `collector.dead-letter`) :
pas de boucle infinie, et on peut analyser le message.

Si RabbitMQ est en panne, l'action de l'utilisateur réussit quand même et l'événement est perdu
(message dans les journaux). Amélioration possible : le pattern *transactional outbox*.

## Sécurité

- **Pas de serveur d'autorisation externe** (pas de Keycloak) : identity crée les jetons JWT signés en **RS256**.
- La **clé privée** reste dans identity (variable `JWT_PRIVATE_KEY`, secret Kubernetes, format PEM PKCS#8).
  Sans clé, identity crée une clé temporaire (développement seulement ; les jetons ne survivent pas à un redémarrage).
- Les autres services téléchargent la **clé publique** (`JWK_SET_URI`) et vérifient la signature, l'expiration et
  l'émetteur (`iss = collector-identity`) de chaque jeton, sans appeler identity à chaque requête.
- Rôles dans le claim `roles` : `USER`, `ADMIN` (compte admin créé au démarrage avec `ADMIN_EMAIL` / `ADMIN_PASSWORD`).
- Connexion : même message et même temps de réponse si l'e-mail n'existe pas (pas d'énumération des comptes).
- Le front garde le jeton dans un cookie `httpOnly`, `SameSite=Lax`, `Secure` (sauf en local) :
  le JavaScript du navigateur ne peut pas le lire. Les formulaires sont des *Server Actions* Next.js (contrôle de l'origine).
- Un article ne peut être vendu qu'une fois : contrainte `UNIQUE (item_id)` dans la base des commandes.

## Données

Un serveur PostgreSQL, **une base et un utilisateur par service** (`identity`, `catalog`, `orders`, `notification`).
Un service ne connaît que ses propres identifiants : il ne peut pas lire la base d'un autre.
Le schéma est créé par **Flyway** au démarrage (`src/main/resources/db/migration`).

## Variables d'environnement

| Variable | Services | Exemple |
|---|---|---|
| `DB_URL`, `DB_USER`, `DB_PASSWORD` | les 4 | `jdbc:postgresql://postgres:5432/catalog` |
| `RABBITMQ_HOST`, `RABBITMQ_PORT`, `RABBITMQ_USER`, `RABBITMQ_PASSWORD` | les 4 | `rabbitmq`, `5672` |
| `JWK_SET_URI` | catalog, order, notification | `http://identity:8080/api/auth/jwks` |
| `JWT_PRIVATE_KEY` | identity | clé RSA PEM PKCS#8 (secret) |
| `ADMIN_EMAIL`, `ADMIN_PASSWORD` | identity | optionnel |
| `CATALOG_URL` | order | `http://catalog:8080` |
| `IDENTITY_URL`, `CATALOG_URL`, `ORDER_URL`, `NOTIFICATION_URL` | web | `http://catalog:8080` |
| `COOKIE_SECURE` | web | `false` seulement en local (http) |

Créer une clé JWT : `openssl genpkey -algorithm RSA -pkeyopt rsa_keygen_bits:2048`.

## Flux réseau (pour les NetworkPolicies Kubernetes)

```
Traefik     ──► web:3000, identity:8080, catalog:8080, order:8080, notification:8080 (chemins /api/...)
web         ──► identity, catalog, order, notification :8080
order       ──► catalog:8080
catalog, order, notification ──► identity:8080 (clé publique JWKS)
4 services  ──► postgres:5432, rabbitmq:5672
```
