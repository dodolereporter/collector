output "app_url" {
  description = "Adresse de l'application."
  value       = module.collector.url
}

output "grafana_url" {
  description = "Adresse de Grafana."
  value       = try(module.monitoring[0].grafana_url, null)
}

output "grafana_admin_password" {
  description = "Mot de passe admin Grafana."
  value       = try(module.monitoring[0].grafana_admin_password, null)
  sensitive   = true
}

output "admin_password" {
  description = "Mot de passe du compte ADMIN de Collector."
  value       = module.collector.admin_password
  sensitive   = true
}
