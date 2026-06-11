output "security_policy_id" {
  value       = google_compute_security_policy.this.id
  description = "ID de la politique Cloud Armor à attacher au backend service."
}

output "security_policy_name" {
  value       = google_compute_security_policy.this.name
  description = "Nom de la politique Cloud Armor."
}
