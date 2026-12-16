# Données : un serveur PostgreSQL (une base par service) et un bus RabbitMQ.
# Simples StatefulSets avec un volume persistant (StorageClass local-path).

# --- PostgreSQL ---------------------------------------------------------------------
# Script lancé une seule fois, à la création de la base (volume vide).
resource "kubernetes_config_map_v1" "postgres_init" {
  metadata {
    name      = "postgres-init"
    namespace = local.ns
  }
  data = {
    "10-databases.sh" = <<-EOT
      #!/bin/sh
      # Une base + un utilisateur par service. Les mots de passe viennent du Secret "postgres".
      set -eu
      for db in ${join(" ", values(local.databases))}; do
        pass_var="DB_PASSWORD_$(echo "$db" | tr '[:lower:]' '[:upper:]')"
        pass="$(printenv "$pass_var")"
        psql -v ON_ERROR_STOP=1 --username "$POSTGRES_USER" --dbname postgres <<SQL
      CREATE ROLE $db LOGIN PASSWORD '$pass';
      CREATE DATABASE $db OWNER $db;
      REVOKE ALL ON DATABASE $db FROM PUBLIC;
      SQL
      done
    EOT
  }
}

resource "kubernetes_service_v1" "postgres" {
  metadata {
    name      = "postgres"
    namespace = local.ns
    labels    = { "app.kubernetes.io/name" = "postgres" }
  }
  spec {
    selector = { "app.kubernetes.io/name" = "postgres" }
    port {
      name        = "postgres"
      port        = 5432
      target_port = "postgres"
    }
  }
}

resource "kubernetes_stateful_set_v1" "postgres" {
  metadata {
    name      = "postgres"
    namespace = local.ns
    labels    = { "app.kubernetes.io/name" = "postgres", "app.kubernetes.io/part-of" = "collector" }
  }

  spec {
    service_name = kubernetes_service_v1.postgres.metadata[0].name
    replicas     = 1

    selector {
      match_labels = { "app.kubernetes.io/name" = "postgres" }
    }

    template {
      metadata {
        labels = { "app.kubernetes.io/name" = "postgres", "app.kubernetes.io/part-of" = "collector" }
      }

      spec {
        automount_service_account_token = false
        enable_service_links            = false

        security_context {
          run_as_non_root = true
          run_as_user     = 70 # utilisateur "postgres" de l'image Alpine
          run_as_group    = 70
          fs_group        = 70
          seccomp_profile {
            type = "RuntimeDefault"
          }
        }

        container {
          name  = "postgres"
          image = var.postgres_image

          port {
            name           = "postgres"
            container_port = 5432
          }

          env {
            name  = "POSTGRES_USER"
            value = "postgres"
          }
          env {
            name  = "PGDATA"
            value = "/var/lib/postgresql/data/pgdata"
          }
          env_from {
            secret_ref {
              name = kubernetes_secret_v1.postgres.metadata[0].name
            }
          }

          resources {
            requests = { cpu = "100m", memory = "256Mi" }
            limits   = { memory = "512Mi" }
          }

          security_context {
            run_as_non_root            = true
            allow_privilege_escalation = false
            capabilities {
              drop = ["ALL"]
            }
          }

          readiness_probe {
            exec {
              command = ["pg_isready", "-U", "postgres", "-h", "127.0.0.1"]
            }
            period_seconds = 5
          }

          liveness_probe {
            exec {
              command = ["pg_isready", "-U", "postgres", "-h", "127.0.0.1"]
            }
            initial_delay_seconds = 30
            period_seconds        = 10
          }

          volume_mount {
            name       = "data"
            mount_path = "/var/lib/postgresql/data"
          }
          volume_mount {
            name       = "init"
            mount_path = "/docker-entrypoint-initdb.d"
            read_only  = true
          }
          volume_mount {
            name       = "run"
            mount_path = "/var/run/postgresql"
          }
        }

        volume {
          name = "init"
          config_map {
            name         = kubernetes_config_map_v1.postgres_init.metadata[0].name
            default_mode = "0555"
          }
        }
        volume {
          name = "run"
          empty_dir {}
        }
      }
    }

    volume_claim_template {
      metadata {
        name = "data"
      }
      spec {
        access_modes       = ["ReadWriteOnce"]
        storage_class_name = var.storage_class
        resources {
          requests = { storage = var.postgres_storage }
        }
      }
    }
  }
}

# --- RabbitMQ -------------------------------------------------------------------------
resource "kubernetes_service_v1" "rabbitmq" {
  metadata {
    name      = "rabbitmq"
    namespace = local.ns
    labels    = { "app.kubernetes.io/name" = "rabbitmq" }
  }
  spec {
    selector = { "app.kubernetes.io/name" = "rabbitmq" }
    port {
      name        = "amqp"
      port        = 5672
      target_port = "amqp"
    }
    port {
      name        = "metrics"
      port        = 15692
      target_port = "metrics"
    }
  }
}

resource "kubernetes_stateful_set_v1" "rabbitmq" {
  metadata {
    name      = "rabbitmq"
    namespace = local.ns
    labels    = { "app.kubernetes.io/name" = "rabbitmq", "app.kubernetes.io/part-of" = "collector" }
  }

  spec {
    service_name = kubernetes_service_v1.rabbitmq.metadata[0].name
    replicas     = 1

    selector {
      match_labels = { "app.kubernetes.io/name" = "rabbitmq" }
    }

    template {
      metadata {
        labels = { "app.kubernetes.io/name" = "rabbitmq", "app.kubernetes.io/part-of" = "collector" }
      }

      spec {
        automount_service_account_token = false
        enable_service_links            = false

        security_context {
          run_as_non_root = true
          run_as_user     = 999 # utilisateur "rabbitmq" de l'image
          run_as_group    = 999
          fs_group        = 999
          seccomp_profile {
            type = "RuntimeDefault"
          }
        }

        container {
          name  = "rabbitmq"
          image = var.rabbitmq_image

          port {
            name           = "amqp"
            container_port = 5672
          }
          port {
            name           = "metrics"
            container_port = 15692 # plugin rabbitmq_prometheus (actif par défaut)
          }

          env {
            name = "RABBITMQ_DEFAULT_USER"
            value_from {
              secret_key_ref {
                name = kubernetes_secret_v1.rabbitmq.metadata[0].name
                key  = "RABBITMQ_USER"
              }
            }
          }
          env {
            name = "RABBITMQ_DEFAULT_PASS"
            value_from {
              secret_key_ref {
                name = kubernetes_secret_v1.rabbitmq.metadata[0].name
                key  = "RABBITMQ_PASSWORD"
              }
            }
          }

          resources {
            requests = { cpu = "100m", memory = "256Mi" }
            limits   = { memory = "512Mi" }
          }

          security_context {
            run_as_non_root            = true
            allow_privilege_escalation = false
            capabilities {
              drop = ["ALL"]
            }
          }

          readiness_probe {
            exec {
              command = ["rabbitmq-diagnostics", "-q", "check_port_connectivity"]
            }
            initial_delay_seconds = 10
            period_seconds        = 15
            timeout_seconds       = 10
          }

          liveness_probe {
            exec {
              command = ["rabbitmq-diagnostics", "-q", "status"]
            }
            initial_delay_seconds = 60
            period_seconds        = 30
            timeout_seconds       = 15
          }

          volume_mount {
            name       = "data"
            mount_path = "/var/lib/rabbitmq"
          }
        }
      }
    }

    volume_claim_template {
      metadata {
        name = "data"
      }
      spec {
        access_modes       = ["ReadWriteOnce"]
        storage_class_name = var.storage_class
        resources {
          requests = { storage = var.rabbitmq_storage }
        }
      }
    }
  }
}
