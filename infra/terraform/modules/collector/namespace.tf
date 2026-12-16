# Namespace isolé, avec le niveau "restricted" des Pod Security Standards :
# Kubernetes refuse tout pod root, privilégié ou sans profil seccomp.
resource "kubernetes_namespace_v1" "this" {
  metadata {
    name = var.namespace
    labels = {
      "app.kubernetes.io/part-of"                  = "collector"
      "pod-security.kubernetes.io/enforce"         = "restricted"
      "pod-security.kubernetes.io/enforce-version" = "latest"
      "pod-security.kubernetes.io/warn"            = "restricted"
      "pod-security.kubernetes.io/audit"           = "restricted"
    }
  }
}

# Secret d'accès au registre, seulement si les images sont privées.
resource "kubernetes_secret_v1" "registry" {
  count = var.registry_token != "" ? 1 : 0

  metadata {
    name      = "registry-credentials"
    namespace = kubernetes_namespace_v1.this.metadata[0].name
  }
  type = "kubernetes.io/dockerconfigjson"
  data = {
    ".dockerconfigjson" = jsonencode({
      auths = {
        (split("/", var.image_registry)[0]) = {
          auth = base64encode("${var.registry_username}:${var.registry_token}")
        }
      }
    })
  }
}

# Pas de quota illimité : protège le cluster si un pod part en boucle.
resource "kubernetes_resource_quota_v1" "this" {
  metadata {
    name      = "collector-quota"
    namespace = kubernetes_namespace_v1.this.metadata[0].name
  }
  spec {
    hard = {
      "requests.cpu"    = "4"
      "requests.memory" = "6Gi"
      "limits.memory"   = "10Gi"
      pods              = "30"
    }
  }
}

# Valeurs par défaut pour tout conteneur qui n'en donne pas (ex. solveur ACME).
resource "kubernetes_limit_range_v1" "this" {
  metadata {
    name      = "collector-defaults"
    namespace = kubernetes_namespace_v1.this.metadata[0].name
  }
  spec {
    limit {
      type            = "Container"
      default_request = { cpu = "50m", memory = "64Mi" }
      default         = { memory = "256Mi" }
    }
  }
}
