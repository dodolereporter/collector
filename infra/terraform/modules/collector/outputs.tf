output "url" {
  description = "Adresse de l'application."
  value       = module.gateway.url
}

output "namespace" {
  description = "Namespace de l'application."
  value       = local.ns
}

output "images" {
  description = "Images déployées."
  value       = local.images
}

output "admin_password" {
  description = "Mot de passe du compte ADMIN (si admin_email est donné)."
  value       = try(random_password.admin[0].result, null)
  sensitive   = true
}
