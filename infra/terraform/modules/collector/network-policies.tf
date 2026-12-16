# Réseau "zéro confiance" dans le namespace : tout est bloqué par défaut,
# puis on ouvre seulement les flux de docs/microservices.md :
#
#   Traefik ──► web:3000, identity, catalog, order, notification :8080
#   web ──► identity, catalog, order, notification :8080
#   order ──► catalog:8080
#   catalog, order, notification ──► identity:8080 (clé publique JWKS)
#   4 services ──► postgres:5432, rabbitmq:5672
#   tous ──► DNS du cluster

locals {
  java_services = ["identity", "catalog", "order", "notification"]
  data_targets  = { postgres = 5432, rabbitmq = 5672 }

  flows = {
    web = {
      port         = 3000
      from_ingress = true
      from_pods    = []
      egress_to    = { for s in local.java_services : s => 8080 }
    }
    identity = {
      port         = 8080
      from_ingress = true
      from_pods    = ["web", "catalog", "order", "notification"]
      egress_to    = local.data_targets
    }
    catalog = {
      port         = 8080
      from_ingress = true
      from_pods    = ["web", "order"]
      egress_to    = merge(local.data_targets, { identity = 8080 })
    }
    order = {
      port         = 8080
      from_ingress = true
      from_pods    = ["web"]
      egress_to    = merge(local.data_targets, { identity = 8080, catalog = 8080 })
    }
    notification = {
      port         = 8080
      from_ingress = true
      from_pods    = ["web"]
      egress_to    = merge(local.data_targets, { identity = 8080 })
    }
    postgres = {
      port         = 5432
      from_ingress = false
      from_pods    = local.java_services
      egress_to    = {}
    }
    rabbitmq = {
      port         = 5672
      from_ingress = false
      from_pods    = local.java_services
      egress_to    = {}
    }
  }
}

resource "kubernetes_network_policy_v1" "default_deny" {
  metadata {
    name      = "default-deny-all"
    namespace = local.ns
  }
  spec {
    pod_selector {}
    policy_types = ["Ingress", "Egress"]
  }
}

resource "kubernetes_network_policy_v1" "allow_dns" {
  metadata {
    name      = "allow-dns"
    namespace = local.ns
  }
  spec {
    pod_selector {}
    policy_types = ["Egress"]
    egress {
      to {
        namespace_selector {
          match_labels = { "kubernetes.io/metadata.name" = "kube-system" }
        }
        pod_selector {
          match_labels = { "k8s-app" = "kube-dns" }
        }
      }
      ports {
        port     = "53"
        protocol = "UDP"
      }
      ports {
        port     = "53"
        protocol = "TCP"
      }
    }
  }
}

resource "kubernetes_network_policy_v1" "component" {
  for_each = local.flows

  metadata {
    name      = each.key
    namespace = local.ns
  }
  spec {
    pod_selector {
      match_labels = { "app.kubernetes.io/name" = each.key }
    }
    policy_types = ["Ingress", "Egress"]

    # Qui peut appeler ce composant.
    ingress {
      dynamic "from" {
        for_each = each.value.from_ingress ? [var.ingress_namespace] : []
        content {
          namespace_selector {
            match_labels = { "kubernetes.io/metadata.name" = from.value }
          }
        }
      }
      dynamic "from" {
        for_each = each.value.from_pods
        content {
          pod_selector {
            match_labels = { "app.kubernetes.io/name" = from.value }
          }
        }
      }
      ports {
        port     = tostring(each.value.port)
        protocol = "TCP"
      }
    }

    # Ce que ce composant peut appeler (en plus du DNS, règle commune).
    dynamic "egress" {
      for_each = each.value.egress_to
      content {
        to {
          pod_selector {
            match_labels = { "app.kubernetes.io/name" = egress.key }
          }
        }
        ports {
          port     = tostring(egress.value)
          protocol = "TCP"
        }
      }
    }
  }
}

# Pods temporaires créés par cert-manager pour le défi HTTP-01 de Let's Encrypt.
resource "kubernetes_network_policy_v1" "acme_solver" {
  count = var.tls_mode == "letsencrypt" ? 1 : 0

  metadata {
    name      = "acme-http01-solver"
    namespace = local.ns
  }
  spec {
    pod_selector {
      match_labels = { "acme.cert-manager.io/http01-solver" = "true" }
    }
    policy_types = ["Ingress"]
    ingress {
      from {
        namespace_selector {
          match_labels = { "kubernetes.io/metadata.name" = var.ingress_namespace }
        }
      }
      ports {
        port     = "8089"
        protocol = "TCP"
      }
    }
  }
}

# Prometheus peut lire les pods de l'application (si le monitoring est activé).
resource "kubernetes_network_policy_v1" "monitoring" {
  count = var.monitoring_namespace != "" ? 1 : 0

  metadata {
    name      = "allow-monitoring"
    namespace = local.ns
  }
  spec {
    pod_selector {}
    policy_types = ["Ingress"]
    ingress {
      from {
        namespace_selector {
          match_labels = { "kubernetes.io/metadata.name" = var.monitoring_namespace }
        }
      }
    }
  }
}
