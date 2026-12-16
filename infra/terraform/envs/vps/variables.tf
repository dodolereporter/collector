variable "kubeconfig" {
  description = "Kubeconfig récupéré par Ansible."
  type        = string
  default     = "../../../.kube/vps.conf"
}

variable "app_hostname" {
  description = "Nom DNS de l'application. Un enregistrement DNS A doit pointer vers l'IP du VPS."
  type        = string
  default     = "collector.cyber-dodo.fr"
}

variable "grafana_hostname" {
  description = "Nom DNS de Grafana (enregistrement A vers le VPS aussi)."
  type        = string
  default     = "grafana.cyber-dodo.fr"
}

variable "letsencrypt_email" {
  description = "E-mail pour Let's Encrypt (avis d'expiration des certificats)."
  type        = string
}

variable "letsencrypt_staging" {
  description = "true pour tester sans risquer la limite de Let's Encrypt (certificat non reconnu)."
  type        = bool
  default     = false
}

variable "image_tag" {
  description = "Tag des images (SHA du commit conseillé)."
  type        = string
  default     = "latest"
}

variable "registry_username" {
  description = "Utilisateur GitHub, si les images GHCR sont privées."
  type        = string
  default     = ""
}

variable "registry_token" {
  description = "PAT GitHub (read:packages), si les images GHCR sont privées."
  type        = string
  default     = ""
  sensitive   = true
}

variable "monitoring_enabled" {
  description = "Installer Prometheus + Grafana (~1,5 Go de RAM : OK avec le VPS de 8 Go)."
  type        = bool
  default     = true
}

variable "admin_email" {
  description = "E-mail du compte ADMIN de Collector (vide = pas de compte admin). Mot de passe : terraform output -raw admin_password."
  type        = string
  default     = ""
}
