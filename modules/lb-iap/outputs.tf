output "lb_ip_address" {
  value       = google_compute_global_address.lb_ip.address
  description = "IP statique du Load Balancer — créer un enregistrement DNS A pointant api_domain vers cette IP"
}

output "lb_url" {
  value       = "https://${var.api_domain}"
  description = "URL HTTPS du backend via le Load Balancer"
}
