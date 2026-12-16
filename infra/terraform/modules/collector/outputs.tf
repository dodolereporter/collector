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
  value       = { for k, c in local.components : k => c.image }
}
