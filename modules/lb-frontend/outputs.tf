output "lb_ip_address" {
  value       = google_compute_global_address.frontend_lb_ip.address
  description = "IP statique du Load Balancer frontend — créer un enregistrement DNS A pointant frontend_domain vers cette IP"
}

output "lb_url" {
  value       = "https://${var.frontend_domain}"
  description = "URL HTTPS du frontend via le Load Balancer"
}
