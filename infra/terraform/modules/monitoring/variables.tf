variable "namespace" {
  description = "Namespace du monitoring."
  type        = string
  default     = "monitoring"
}

variable "chart_version" {
  description = "Version du chart kube-prometheus-stack."
  type        = string
  default     = "96.3.0"
}

variable "grafana_hostname" {
  description = "Nom DNS de Grafana (ex. grafana.mon-domaine.fr)."
  type        = string
}

variable "retention" {
  description = "Durée de conservation des métriques."
  type        = string
  default     = "3d"
}

variable "alertmanager_enabled" {
  description = "Déployer Alertmanager (alertes). Désactivé par défaut pour économiser la RAM."
  type        = bool
  default     = false
}

variable "tls_mode" {
  description = "cluster-issuer (lab) ou letsencrypt (VPS)."
  type        = string
  default     = "cluster-issuer"
}

variable "cluster_issuer" {
  description = "ClusterIssuer utilisé quand tls_mode = cluster-issuer."
  type        = string
  default     = "collector-ca"
}

variable "letsencrypt_email" {
  description = "E-mail du compte Let's Encrypt."
  type        = string
  default     = ""
}

variable "letsencrypt_staging" {
  description = "Utiliser le serveur de test Let's Encrypt."
  type        = bool
  default     = false
}
