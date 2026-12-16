variable "kubeconfig" {
  description = "Kubeconfig récupéré par Ansible."
  type        = string
  default     = "../../../.kube/lab.conf"
}

variable "ingress_ip" {
  description = "IP MetalLB de Traefik (voir inventories/lab/group_vars/all.yml)."
  type        = string
  default     = "192.168.56.200"
}

variable "image_tag" {
  description = "Tag des images (SHA du commit conseillé, ou latest)."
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
  description = "Installer Prometheus + Grafana (~1,5 Go de RAM)."
  type        = bool
  default     = true
}

variable "admin_email" {
  description = "E-mail du compte ADMIN de Collector (vide = pas de compte admin). Mot de passe : terraform output -raw admin_password."
  type        = string
  default     = ""
}
