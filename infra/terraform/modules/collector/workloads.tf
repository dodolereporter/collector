# Les services de l'application (voir docs/microservices.md) :
# identity, catalog, order, notification (Spring Boot) et web (Next.js).
locals {
  ns = kubernetes_namespace_v1.this.metadata[0].name

  jwks_uri  = "http://identity:8080/api/auth/jwks"
  java_opts = "-XX:MaxRAMPercentage=75 -XX:+ExitOnOutOfMemoryError"

  # Réglages communs aux 4 services Spring Boot.
  java_defaults = {
    port           = 8080
    uid            = 10001
    liveness_path  = "/actuator/health/liveness"
    readiness_path = "/actuator/health/readiness"
    writable_dirs  = { tmp = "/tmp" }
    requests       = { cpu = "100m", memory = "320Mi" }
    limits         = { memory = "512Mi" }
    rabbitmq       = true
  }

  components = {
    identity = merge(local.java_defaults, {
      env         = { JAVA_TOOL_OPTIONS = local.java_opts }
      secret_refs = ["identity-db", "identity-keys"]
    })
    catalog = merge(local.java_defaults, {
      env         = { JAVA_TOOL_OPTIONS = local.java_opts, JWK_SET_URI = local.jwks_uri }
      secret_refs = ["catalog-db"]
    })
    order = merge(local.java_defaults, {
      env = {
        JAVA_TOOL_OPTIONS = local.java_opts
        JWK_SET_URI       = local.jwks_uri
        CATALOG_URL       = "http://catalog:8080"
      }
      secret_refs = ["order-db"]
    })
    notification = merge(local.java_defaults, {
      env         = { JAVA_TOOL_OPTIONS = local.java_opts, JWK_SET_URI = local.jwks_uri }
      secret_refs = ["notification-db"]
    })
    web = {
      port = 3000
      uid  = 1000 # utilisateur "node" de l'image officielle
      env = {
        IDENTITY_URL     = "http://identity:8080"
        CATALOG_URL      = "http://catalog:8080"
        ORDER_URL        = "http://order:8080"
        NOTIFICATION_URL = "http://notification:8080"
      }
      secret_refs    = []
      liveness_path  = "/"
      readiness_path = "/"
      writable_dirs  = { tmp = "/tmp", "next-cache" = "/app/.next/cache" }
      requests       = { cpu = "50m", memory = "128Mi" }
      limits         = { memory = "256Mi" }
      rabbitmq       = false
    }
  }

  images = {
    for name, _ in local.components :
    name => "${var.image_registry}/collector-${name}:${lookup(var.image_tags, name, var.image_tag)}"
  }

  labels = {
    for name, _ in local.components : name => {
      "app.kubernetes.io/name"       = name
      "app.kubernetes.io/part-of"    = "collector"
      "app.kubernetes.io/managed-by" = "terraform"
    }
  }
}

# Un compte de service par composant, sans jeton monté (ils n'appellent pas l'API Kubernetes).
resource "kubernetes_service_account_v1" "this" {
  for_each = local.components

  metadata {
    name      = each.key
    namespace = local.ns
    labels    = local.labels[each.key]
  }
  automount_service_account_token = false
}

resource "kubernetes_deployment_v1" "this" {
  for_each = local.components

  metadata {
    name      = each.key
    namespace = local.ns
    labels    = local.labels[each.key]
  }

  spec {
    replicas               = var.replicas
    revision_history_limit = 5

    selector {
      match_labels = { "app.kubernetes.io/name" = each.key }
    }

    strategy {
      type = "RollingUpdate"
      rolling_update {
        max_surge       = "1"
        max_unavailable = "0" # zéro coupure pendant une mise à jour
      }
    }

    template {
      metadata {
        labels = local.labels[each.key]
      }

      spec {
        service_account_name            = kubernetes_service_account_v1.this[each.key].metadata[0].name
        automount_service_account_token = false
        enable_service_links            = false

        dynamic "image_pull_secrets" {
          for_each = kubernetes_secret_v1.registry
          content {
            name = image_pull_secrets.value.metadata[0].name
          }
        }

        security_context {
          run_as_non_root = true
          run_as_user     = each.value.uid
          run_as_group    = each.value.uid
          fs_group        = each.value.uid
          seccomp_profile {
            type = "RuntimeDefault"
          }
        }

        # Répartit les pods sur des nœuds différents (panne d'un worker = pas de coupure).
        topology_spread_constraint {
          max_skew           = 1
          topology_key       = "kubernetes.io/hostname"
          when_unsatisfiable = "ScheduleAnyway"
          label_selector {
            match_labels = { "app.kubernetes.io/name" = each.key }
          }
        }

        container {
          name              = each.key
          image             = local.images[each.key]
          image_pull_policy = "Always"

          port {
            name           = "http"
            container_port = each.value.port
          }

          dynamic "env" {
            for_each = each.value.env
            content {
              name  = env.key
              value = env.value
            }
          }

          # Identifiants RabbitMQ (Secret commun aux 4 services Java).
          dynamic "env" {
            for_each = each.value.rabbitmq ? {
              RABBITMQ_HOST = "rabbitmq"
              RABBITMQ_PORT = "5672"
            } : {}
            content {
              name  = env.key
              value = env.value
            }
          }

          dynamic "env_from" {
            for_each = each.value.rabbitmq ? [kubernetes_secret_v1.rabbitmq.metadata[0].name] : []
            content {
              secret_ref {
                name = env_from.value
              }
            }
          }

          # Secrets propres au service (base de données, clé JWT).
          dynamic "env_from" {
            for_each = each.value.secret_refs
            content {
              secret_ref {
                name = env_from.value
              }
            }
          }

          resources {
            requests = each.value.requests
            limits   = each.value.limits
          }

          security_context {
            run_as_non_root            = true
            allow_privilege_escalation = false
            read_only_root_filesystem  = true
            privileged                 = false
            capabilities {
              drop = ["ALL"]
            }
          }

          # Démarrage lent de la JVM : la sonde de démarrage laisse jusqu'à 2 minutes.
          startup_probe {
            http_get {
              path = each.value.liveness_path
              port = "http"
            }
            period_seconds    = 5
            failure_threshold = 24
          }

          liveness_probe {
            http_get {
              path = each.value.liveness_path
              port = "http"
            }
            period_seconds    = 10
            failure_threshold = 3
          }

          readiness_probe {
            http_get {
              path = each.value.readiness_path
              port = "http"
            }
            period_seconds    = 5
            failure_threshold = 3
          }

          dynamic "volume_mount" {
            for_each = each.value.writable_dirs
            content {
              name       = volume_mount.key
              mount_path = volume_mount.value
            }
          }
        }

        dynamic "volume" {
          for_each = each.value.writable_dirs
          content {
            name = volume.key
            empty_dir {
              size_limit = "128Mi"
            }
          }
        }
      }
    }
  }

  # Le HPA gère le nombre de pods : Terraform ne doit pas le remettre à zéro.
  lifecycle {
    ignore_changes = [spec[0].replicas]
  }

  # Les secrets et les données doivent exister avant les services (Flyway crée les tables au démarrage).
  depends_on = [
    kubernetes_secret_v1.db,
    kubernetes_secret_v1.identity,
    kubernetes_stateful_set_v1.postgres,
    kubernetes_stateful_set_v1.rabbitmq,
  ]
}

resource "kubernetes_service_v1" "this" {
  for_each = local.components

  metadata {
    name      = each.key
    namespace = local.ns
    labels    = local.labels[each.key]
  }
  spec {
    type     = "ClusterIP"
    selector = { "app.kubernetes.io/name" = each.key }
    port {
      name        = "http"
      port        = each.value.port
      target_port = "http"
    }
  }
}

# Montée en charge automatique selon le CPU (nécessite metrics-server).
resource "kubernetes_horizontal_pod_autoscaler_v2" "this" {
  for_each = local.components

  metadata {
    name      = each.key
    namespace = local.ns
  }
  spec {
    min_replicas = var.replicas
    max_replicas = var.max_replicas
    scale_target_ref {
      api_version = "apps/v1"
      kind        = "Deployment"
      name        = kubernetes_deployment_v1.this[each.key].metadata[0].name
    }
    metric {
      type = "Resource"
      resource {
        name = "cpu"
        target {
          type                = "Utilization"
          average_utilization = 70
        }
      }
    }
  }
}

# Pendant une maintenance de nœud (kubectl drain), au moins 1 pod reste en ligne.
resource "kubernetes_pod_disruption_budget_v1" "this" {
  for_each = local.components

  metadata {
    name      = each.key
    namespace = local.ns
  }
  spec {
    # 2 pods ou plus : au moins 1 reste en ligne. 1 seul pod (VPS) : le drain reste possible.
    min_available   = var.replicas > 1 ? "1" : null
    max_unavailable = var.replicas > 1 ? null : "1"
    selector {
      match_labels = { "app.kubernetes.io/name" = each.key }
    }
  }
}
