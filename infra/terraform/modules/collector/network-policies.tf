# Réseau "zéro confiance" dans le namespace : tout est bloqué par défaut,
# puis on ouvre seulement les flux nécessaires.
#
#   Traefik ──► web:3000 ──► api:8080
#   Traefik ──► api:8080 (chemin /api)
#   Traefik ──► solveur ACME:8089 (Let's Encrypt)
#   tous ──► DNS du cluster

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

resource "kubernetes_network_policy_v1" "web" {
  metadata {
    name      = "web"
    namespace = local.ns
  }
  spec {
    pod_selector {
      match_labels = { "app.kubernetes.io/name" = "web" }
    }
    policy_types = ["Ingress", "Egress"]

    ingress {
      from {
        namespace_selector {
          match_labels = { "kubernetes.io/metadata.name" = var.ingress_namespace }
        }
      }
      ports {
        port     = "3000"
        protocol = "TCP"
      }
    }

    # Le front (rendu serveur) appelle seulement l'API.
    egress {
      to {
        pod_selector {
          match_labels = { "app.kubernetes.io/name" = "api" }
        }
      }
      ports {
        port     = "8080"
        protocol = "TCP"
      }
    }
  }
}

resource "kubernetes_network_policy_v1" "api" {
  metadata {
    name      = "api"
    namespace = local.ns
  }
  spec {
    pod_selector {
      match_labels = { "app.kubernetes.io/name" = "api" }
    }
    policy_types = ["Ingress", "Egress"]

    ingress {
      from {
        pod_selector {
          match_labels = { "app.kubernetes.io/name" = "web" }
        }
      }
      from {
        namespace_selector {
          match_labels = { "kubernetes.io/metadata.name" = var.ingress_namespace }
        }
      }
      ports {
        port     = "8080"
        protocol = "TCP"
      }
    }

    # L'API n'a besoin de rien joindre (pas de base de données pour l'instant).
    # Une règle egress vide = aucune sortie autorisée (sauf DNS, règle commune).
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
