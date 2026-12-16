#!/bin/sh
# Une base et un utilisateur par microservice (aucun service ne lit la base d'un autre).
# Lancé une seule fois par l'image postgres, au premier démarrage.
set -eu
for svc in identity catalog orders notification; do
  psql -v ON_ERROR_STOP=1 --username "$POSTGRES_USER" <<SQL
CREATE USER "$svc" WITH PASSWORD '$svc';
CREATE DATABASE "$svc" OWNER "$svc";
REVOKE ALL ON DATABASE "$svc" FROM PUBLIC;
SQL
done
