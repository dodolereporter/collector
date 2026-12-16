# Environnement "vps" : cluster kubeadm à 1 nœud sur le VPS, avec un vrai domaine
# et de vrais certificats Let's Encrypt.
#   cd infra/terraform/envs/vps && terraform init && terraform apply

provider "kubernetes" {
  config_path = var.kubeconfig
}

provider "helm" {
  kubernetes = {
    config_path = var.kubeconfig
  }
}

module "collector" {
  source = "../../modules/collector"

  hostname          = "${var.app_subdomain}.${var.domain}"
  api_image_tag     = var.image_tag
  web_image_tag     = var.image_tag
  registry_username = var.registry_username
  registry_token    = var.registry_token
  # Un seul nœud : 1 pod minimum par service suffit.
  api_replicas         = 1
  web_replicas         = 1
  max_replicas         = 3
  tls_mode             = "letsencrypt"
  letsencrypt_email    = var.letsencrypt_email
  letsencrypt_staging  = var.letsencrypt_staging
  monitoring_namespace = var.monitoring_enabled ? "monitoring" : ""
}

module "monitoring" {
  source = "../../modules/monitoring"
  count  = var.monitoring_enabled ? 1 : 0

  grafana_hostname    = "${var.grafana_subdomain}.${var.domain}"
  retention           = "7d"
  tls_mode            = "letsencrypt"
  letsencrypt_email   = var.letsencrypt_email
  letsencrypt_staging = var.letsencrypt_staging
}
