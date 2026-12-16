variable "namespace" {
  description = "Namespace de l'application."
  type        = string
  default     = "collector"
}

variable "hostname" {
  description = "Nom DNS de l'application (ex. collector.mon-domaine.fr)."
  type        = string
}

variable "image_registry" {
  description = "Registre des images publiées par la CI (images collector-api et collector-web)."
  type        = string
  default     = "ghcr.io/dodolereporter"
}

variable "api_image_tag" {
  description = "Tag de l'image de l'API. Utilisez le SHA du commit en production, pas latest."
  type        = string
  default     = "latest"
}

variable "web_image_tag" {
  description = "Tag de l'image du front."
  type        = string
  default     = "latest"
}

variable "registry_username" {
  description = "Utilisateur du registre (si les images sont privées). Vide = images publiques."
  type        = string
  default     = ""
}

variable "registry_token" {
  description = "Jeton en lecture seule du registre (GitHub PAT avec read:packages)."
  type        = string
  default     = ""
  sensitive   = true
}

variable "api_replicas" {
  description = "Nombre minimal de pods de l'API (HPA)."
  type        = number
  default     = 2
}

variable "web_replicas" {
  description = "Nombre minimal de pods du front (HPA)."
  type        = number
  default     = 2
}

variable "max_replicas" {
  description = "Nombre maximal de pods par service (HPA)."
  type        = number
  default     = 5
}

variable "ingress_namespace" {
  description = "Namespace du contrôleur Traefik (pour les NetworkPolicies)."
  type        = string
  default     = "traefik"
}

variable "monitoring_namespace" {
  description = "Namespace de Prometheus, autorisé à lire les métriques. Vide = pas de règle."
  type        = string
  default     = ""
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
