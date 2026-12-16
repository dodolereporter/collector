variable "name" {
  description = "Nom de la Gateway (et préfixe des objets créés)."
  type        = string
}

variable "namespace" {
  description = "Namespace où créer la Gateway, le certificat et les routes."
  type        = string
}

variable "hostname" {
  description = "Nom DNS public servi par cette Gateway (ex. collector.mon-domaine.fr)."
  type        = string
}

variable "gateway_class" {
  description = "GatewayClass du contrôleur (installée par Ansible)."
  type        = string
  default     = "traefik"
}

variable "http_port" {
  description = "Port du point d'entrée HTTP de Traefik (pas le port public 80)."
  type        = number
  default     = 8000
}

variable "https_port" {
  description = "Port du point d'entrée HTTPS de Traefik (pas le port public 443)."
  type        = number
  default     = 8443
}

variable "tls_mode" {
  description = "cluster-issuer : CA déjà présente (lab). letsencrypt : vrai certificat public (VPS)."
  type        = string
  default     = "cluster-issuer"
  validation {
    condition     = contains(["cluster-issuer", "letsencrypt"], var.tls_mode)
    error_message = "tls_mode doit valoir \"cluster-issuer\" ou \"letsencrypt\"."
  }
}

variable "cluster_issuer" {
  description = "Nom du ClusterIssuer quand tls_mode = cluster-issuer."
  type        = string
  default     = "collector-ca"
}

variable "letsencrypt_email" {
  description = "E-mail du compte Let's Encrypt (avis d'expiration)."
  type        = string
  default     = ""
}

variable "letsencrypt_staging" {
  description = "true = serveur de test Let's Encrypt (pas de limite de quota, certificat non reconnu)."
  type        = bool
  default     = false
}
