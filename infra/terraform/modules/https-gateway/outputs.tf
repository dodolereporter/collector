output "gateway_name" {
  description = "Nom de la Gateway, à mettre dans parentRefs des HTTPRoute."
  value       = var.name
}

output "https_section" {
  description = "Nom du listener HTTPS."
  value       = "https"
}

output "url" {
  description = "Adresse publique."
  value       = "https://${var.hostname}"
}
