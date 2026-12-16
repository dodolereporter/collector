#!/usr/bin/env bash
# Test de bout en bout : un parcours complet qui traverse tous les microservices.
#   1. le front affiche le catalogue           (web -> catalog)
#   2. Alice et Bob créent un compte            (identity, événement user.registered)
#   3. Alice met un objet en vente              (catalog, événement item.published)
#   4. Bob l'achète                             (order -> catalog, événement order.paid)
#   5. l'objet sort du catalogue                (catalog écoute order.paid)
#   6. Alice et Bob reçoivent leurs notifications (notification écoute le bus)
# Usage : scripts/e2e.sh   (services lancés avec docker compose, ports 3000 et 8081-8084)
set -euo pipefail

WEB=${WEB_URL:-http://localhost:3000}
IDENTITY=${IDENTITY_URL:-http://localhost:8081}
CATALOG=${CATALOG_URL:-http://localhost:8082}
ORDER=${ORDER_URL:-http://localhost:8083}
NOTIFICATION=${NOTIFICATION_URL:-http://localhost:8084}
RUN=$(date +%s)

step() { printf '\n== %s\n' "$*"; }
fail() { echo "ÉCHEC : $*" >&2; exit 1; }
json() { python3 -c "import json,sys; print(json.load(sys.stdin)$1)"; }

# Attend qu'une commande réussisse (60 essais, 2 s entre chaque).
wait_for() {
  local what=$1; shift
  for _ in $(seq 1 60); do
    if "$@" >/dev/null 2>&1; then return 0; fi
    sleep 2
  done
  fail "$what"
}

step "Attente du démarrage des services"
for url in "$IDENTITY" "$CATALOG" "$ORDER" "$NOTIFICATION"; do
  wait_for "$url ne démarre pas" curl -fsS "$url/actuator/health/readiness"
done
wait_for "le front n'affiche pas le catalogue" sh -c "curl -fsS '$WEB/' | grep -q 'Abbey Road'"
echo "OK : tous les services répondent, le front affiche le catalogue"

step "Inscription et connexion"
register() {
  curl -fsS -X POST "$IDENTITY/api/auth/register" -H 'Content-Type: application/json' \
    -d "{\"email\":\"$1-$RUN@example.com\",\"password\":\"motdepasse-$1\",\"displayName\":\"$1\"}" >/dev/null
  curl -fsS -X POST "$IDENTITY/api/auth/login" -H 'Content-Type: application/json' \
    -d "{\"email\":\"$1-$RUN@example.com\",\"password\":\"motdepasse-$1\"}" | json "['token']"
}
ALICE=$(register alice)
BOB=$(register bob)
echo "OK : 2 comptes, 2 jetons JWT"

step "Sécurité : sans jeton, publier est refusé"
code=$(curl -s -o /dev/null -w '%{http_code}' -X POST "$CATALOG/api/items" -H 'Content-Type: application/json' -d '{}')
[ "$code" = 401 ] || fail "attendu 401, reçu $code"
echo "OK : 401"

step "Alice met un objet en vente"
ITEM=$(curl -fsS -X POST "$CATALOG/api/items" -H "Authorization: Bearer $ALICE" -H 'Content-Type: application/json' \
  -d "{\"title\":\"Game Boy 1989 ($RUN)\",\"category\":\"jouets\",\"price\":120}" | json "['id']")
echo "OK : article $ITEM"

step "Bob achète l'objet"
ORDER_JSON=$(curl -fsS -X POST "$ORDER/api/orders" -H "Authorization: Bearer $BOB" -H 'Content-Type: application/json' \
  -d "{\"itemId\":$ITEM}")
echo "$ORDER_JSON"
[ "$(echo "$ORDER_JSON" | json "['commission']")" = "6.0" ] || fail "commission attendue : 6.0"

step "Un 2e achat du même objet est refusé"
code=$(curl -s -o /dev/null -w '%{http_code}' -X POST "$ORDER/api/orders" -H "Authorization: Bearer $ALICE" \
  -H 'Content-Type: application/json' -d "{\"itemId\":$ITEM}")
[ "$code" = 409 ] || [ "$code" = 400 ] || fail "attendu 409, reçu $code"
echo "OK : $code"

step "L'objet passe à « vendu » (événement order.paid reçu par catalog)"
wait_for "l'article n'est pas passé à SOLD" sh -c \
  "curl -fsS '$CATALOG/api/items/$ITEM' | grep -q '\"status\":\"SOLD\"'"
echo "OK : SOLD"

step "Notifications (événements reçus par notification)"
wait_for "notification de vente absente pour Alice" sh -c \
  "curl -fsS -H 'Authorization: Bearer $ALICE' '$NOTIFICATION/api/notifications' | grep -q 'est vendu'"
wait_for "notification d'achat absente pour Bob" sh -c \
  "curl -fsS -H 'Authorization: Bearer $BOB' '$NOTIFICATION/api/notifications' | grep -q 'Commande confirmée'"
curl -fsS -H "Authorization: Bearer $ALICE" "$NOTIFICATION/api/notifications"; echo
echo
echo "Parcours complet réussi."
