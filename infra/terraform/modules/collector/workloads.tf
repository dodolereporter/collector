# Les deux services de l'application : l'API Spring Boot et le front Next.js.
locals {
  ns = kubernetes_namespace_v1.this.metadata[0].name

  components = {
    api = {
      image    = "${var.image_registry}/collector-api:${var.api_image_tag}"
      port     = 8080
      replicas = var.api_replicas
      # L'image crée un utilisateur système ; on force un UID non root connu.
      uid = 10001
      env = {
        CORS_ORIGIN       = "https://${var.hostname}"
        JAVA_TOOL_OPTIONS = "-XX:MaxRAMPercentage=75 -XX:+ExitOnOutOfMemoryError"
      }
      # Sondes Spring Boot Actuator (management.endpoint.health.probes.enabled=true)
      liveness_path  = "/actuator/health/liveness"
      readiness_path = "/actuator/health/readiness"
      # Dossiers en écriture (le reste du disque du conteneur est en lecture seule)
      writable_dirs = { tmp = "/tmp" }
      requests      = { cpu = "100m", memory = "320Mi" }
      limits        = { memory = "512Mi" }
    }
    web = {
      image    = "${var.image_registry}/collector-web:${var.web_image_tag}"
      port     = 3000
      replicas = var.web_replicas
      uid      = 1000 # utilisateur "node" de l'image officielle
      env = {
        API_URL = "http://api.${local.ns}.svc.cluster.local:8080"
      }
      liveness_path  = "/"
      readiness_path = "/"
      writable_dirs  = { tmp = "/tmp", "next-cache" = "/app/.next/cache" }
      requests       = { cpu = "50m", memory = "128Mi" }
      limits         = { memory = "256Mi" }
    }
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
    replicas               = each.value.replicas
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
          image             = each.value.image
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
    min_replicas = each.value.replicas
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
    min_available = "1"
    selector {
      match_labels = { "app.kubernetes.io/name" = each.key }
    }
  }
}
