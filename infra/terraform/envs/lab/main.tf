# Environnement "lab" : cluster kubeadm sur les VMs Vagrant/VMware.
#   cd infra/terraform/envs/lab && terraform init && terraform apply

provider "kubernetes" {
  config_path = var.kubeconfig
}

provider "helm" {
  kubernetes = {
    config_path = var.kubeconfig
  }
}

locals {
  # nip.io : "collector.192.168.56.200.nip.io" pointe vers 192.168.56.200, sans DNS à gérer.
  app_hostname     = "collector.${var.ingress_ip}.nip.io"
  grafana_hostname = "grafana.${var.ingress_ip}.nip.io"
}

module "collector" {
  source = "../../modules/collector"

  hostname             = local.app_hostname
  image_tag            = var.image_tag
  admin_email          = var.admin_email
  registry_username    = var.registry_username
  registry_token       = var.registry_token
  tls_mode             = "cluster-issuer"
  cluster_issuer       = "collector-ca"
  monitoring_namespace = var.monitoring_enabled ? "monitoring" : ""
}

module "monitoring" {
  source = "../../modules/monitoring"
  count  = var.monitoring_enabled ? 1 : 0

  grafana_hostname = local.grafana_hostname
  tls_mode         = "cluster-issuer"
  cluster_issuer   = "collector-ca"
}
