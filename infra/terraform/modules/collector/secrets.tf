# Tous les secrets sont générés par Terraform : aucun mot de passe dans git.
# Ils sont gardés dans l'état Terraform (à protéger) et dans des Secrets Kubernetes,
# chiffrés dans etcd (configuration Ansible).

locals {
  # Nom de la variable d'environnement lue par identity (clé au format PEM PKCS#8).
  jwt_env_name = "JWT_PRIVATE_KEY"

  # Une base et un utilisateur par service : un service ne peut pas lire la base d'un autre.
  databases = {
    identity     = "identity"
    catalog      = "catalog"
    order        = "orders"
    notification = "notification"
  }
}

resource "random_password" "db" {
  for_each = local.databases
  length   = 32
  special  = false
}

resource "random_password" "postgres_admin" {
  length  = 32
  special = false
}

resource "random_password" "rabbitmq" {
  length  = 32
  special = false
}

resource "random_password" "admin" {
  count   = var.admin_email != "" ? 1 : 0
  length  = 20
  special = false
}

# Clé de signature des jetons JWT (RS256). Tous les pods identity partagent la même clé.
resource "tls_private_key" "jwt" {
  algorithm = "RSA"
  rsa_bits  = 2048
}

# Identifiants de base de chaque service (lus seulement par ce service).
resource "kubernetes_secret_v1" "db" {
  for_each = local.databases

  metadata {
    name      = "${each.key}-db"
    namespace = local.ns
  }
  data = {
    DB_URL      = "jdbc:postgresql://postgres:5432/${each.value}"
    DB_USER     = each.value
    DB_PASSWORD = random_password.db[each.key].result
  }
}

# Mot de passe du superutilisateur + mots de passe des services, pour le script d'initialisation.
resource "kubernetes_secret_v1" "postgres" {
  metadata {
    name      = "postgres"
    namespace = local.ns
  }
  data = merge(
    { POSTGRES_PASSWORD = random_password.postgres_admin.result },
    { for k, db in local.databases : "DB_PASSWORD_${upper(db)}" => random_password.db[k].result },
  )
}

resource "kubernetes_secret_v1" "rabbitmq" {
  metadata {
    name      = "rabbitmq"
    namespace = local.ns
  }
  data = {
    RABBITMQ_USER     = "collector"
    RABBITMQ_PASSWORD = random_password.rabbitmq.result
  }
}

resource "kubernetes_secret_v1" "identity" {
  metadata {
    name      = "identity-keys"
    namespace = local.ns
  }
  data = merge(
    { (local.jwt_env_name) = tls_private_key.jwt.private_key_pem_pkcs8 },
    var.admin_email != "" ? {
      ADMIN_EMAIL    = var.admin_email
      ADMIN_PASSWORD = random_password.admin[0].result
    } : {},
  )
}
