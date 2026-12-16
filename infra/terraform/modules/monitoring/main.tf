# Supervision du cluster : Prometheus (métriques) + Grafana (tableaux de bord).
# node-exporter lit les métriques des machines : ce namespace ne peut pas être "restricted".
resource "kubernetes_namespace_v1" "this" {
  metadata {
    name = var.namespace
    labels = {
      "pod-security.kubernetes.io/enforce" = "privileged"
      "pod-security.kubernetes.io/warn"    = "baseline"
    }
  }
}

# Mot de passe admin Grafana : aléatoire, gardé dans un Secret (jamais dans git).
resource "random_password" "grafana_admin" {
  length  = 24
  special = false
}

locals {
  # Noms des clés dans le Secret (pas des mots de passe).
  grafana_user_key   = "admin-user"
  grafana_secret_key = "admin-password"
}

resource "kubernetes_secret_v1" "grafana_admin" {
  metadata {
    name      = "grafana-admin"
    namespace = kubernetes_namespace_v1.this.metadata[0].name
  }
  data = {
    (local.grafana_user_key)   = "admin"
    (local.grafana_secret_key) = random_password.grafana_admin.result
  }
}

resource "helm_release" "kube_prometheus_stack" {
  name       = "kps"
  namespace  = kubernetes_namespace_v1.this.metadata[0].name
  repository = "https://prometheus-community.github.io/helm-charts"
  chart      = "kube-prometheus-stack"
  version    = var.chart_version
  timeout    = 900

  values = [yamlencode({
    alertmanager = { enabled = var.alertmanager_enabled }
    # Composants que kubeadm n'expose pas hors du nœud : on évite des alertes inutiles.
    kubeEtcd              = { enabled = false }
    kubeControllerManager = { enabled = false }
    kubeScheduler         = { enabled = false }
    kubeProxy             = { enabled = false }
    grafana = {
      admin = {
        existingSecret = kubernetes_secret_v1.grafana_admin.metadata[0].name
        userKey        = local.grafana_user_key
        passwordKey    = local.grafana_secret_key
      }
      "grafana.ini" = {
        server    = { root_url = "https://${var.grafana_hostname}" }
        analytics = { reporting_enabled = false, check_for_updates = false }
        users     = { allow_sign_up = false }
      }
      resources = { requests = { cpu = "50m", memory = "128Mi" }, limits = { memory = "384Mi" } }
    }
    prometheus = {
      prometheusSpec = {
        retention = var.retention
        # Prend tous les ServiceMonitor/PodMonitor du cluster, pas seulement ceux du chart.
        serviceMonitorSelectorNilUsesHelmValues = false
        podMonitorSelectorNilUsesHelmValues     = false
        ruleSelectorNilUsesHelmValues           = false
        resources = {
          requests = { cpu = "100m", memory = "512Mi" }
          limits   = { memory = "1Gi" }
        }
        # Métriques de Traefik (requêtes, codes HTTP, latence) sans CRD supplémentaire.
        additionalScrapeConfigs = [{
          job_name = "traefik"
          kubernetes_sd_configs = [{
            role       = "endpoints"
            namespaces = { names = ["traefik"] }
          }]
          relabel_configs = [{
            source_labels = ["__meta_kubernetes_service_name", "__meta_kubernetes_endpoint_port_name"]
            regex         = "traefik-metrics;metrics"
            action        = "keep"
          }]
        }]
      }
    }
  })]
}

# Grafana en HTTPS, avec la même brique que l'application.
module "gateway" {
  source = "../https-gateway"

  name                = "grafana"
  namespace           = kubernetes_namespace_v1.this.metadata[0].name
  hostname            = var.grafana_hostname
  tls_mode            = var.tls_mode
  cluster_issuer      = var.cluster_issuer
  letsencrypt_email   = var.letsencrypt_email
  letsencrypt_staging = var.letsencrypt_staging
}

resource "kubernetes_manifest" "grafana_route" {
  manifest = {
    apiVersion = "gateway.networking.k8s.io/v1"
    kind       = "HTTPRoute"
    metadata = {
      name      = "grafana"
      namespace = kubernetes_namespace_v1.this.metadata[0].name
    }
    spec = {
      parentRefs = [{ name = module.gateway.gateway_name, sectionName = module.gateway.https_section }]
      hostnames  = [var.grafana_hostname]
      rules = [{
        backendRefs = [{ name = "${helm_release.kube_prometheus_stack.name}-grafana", port = 80 }]
      }]
    }
  }
}
