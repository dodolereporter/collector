variable "kubeconfig" {
  description = "Kubeconfig récupéré par Ansible."
  type        = string
  default     = "../../../.kube/vps.conf"
}

variable "domain" {
  description = "Votre nom de domaine (ex. mon-domaine.fr). Les enregistrements DNS A doivent pointer vers le VPS."
  type        = string
}

variable "app_subdomain" {
  description = "Sous-domaine de l'application."
  type        = string
  default     = "collector"
}

variable "grafana_subdomain" {
  description = "Sous-domaine de Grafana."
  type        = string
  default     = "grafana"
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
  description = "Installer Prometheus + Grafana (~1,5 Go de RAM : VPS de 8 Go conseillé)."
  type        = bool
  default     = false
}
