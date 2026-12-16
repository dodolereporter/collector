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
  description = "Registre des images publiées par la CI (images collector-<service>)."
  type        = string
  default     = "ghcr.io/dodolereporter"
}

variable "image_tag" {
  description = "Tag commun des images. Utilisez le SHA du commit en production, pas latest."
  type        = string
  default     = "latest"
}

variable "image_tags" {
  description = "Tag par service, pour remplacer image_tag (ex. { catalog = \"abc123\" })."
  type        = map(string)
  default     = {}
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

variable "replicas" {
  description = "Nombre minimal de pods par service (HPA). 2 = pas de coupure si un nœud tombe."
  type        = number
  default     = 2
}

variable "max_replicas" {
  description = "Nombre maximal de pods par service (HPA)."
  type        = number
  default     = 4
}

variable "admin_email" {
  description = "E-mail du compte ADMIN créé par identity au démarrage (vide = pas de compte admin)."
  type        = string
  default     = ""
}

variable "postgres_image" {
  description = "Image PostgreSQL."
  type        = string
  default     = "postgres:18.7-alpine"
}

variable "rabbitmq_image" {
  description = "Image RabbitMQ."
  type        = string
  default     = "rabbitmq:4.4.2"
}

variable "storage_class" {
  description = "StorageClass des volumes (local-path, installée par Ansible)."
  type        = string
  default     = "local-path"
}

variable "postgres_storage" {
  description = "Taille du volume PostgreSQL."
  type        = string
  default     = "5Gi"
}

variable "rabbitmq_storage" {
  description = "Taille du volume RabbitMQ."
  type        = string
  default     = "2Gi"
}

variable "login_rate_limit" {
  description = "Tentatives de connexion par minute et par adresse IP (/api/auth/login)."
  type        = number
  default     = 10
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
