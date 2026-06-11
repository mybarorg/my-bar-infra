output "frontend_lb_ip_address" {
  description = "IP statique du Load Balancer frontend — créer un enregistrement DNS A pour frontend_domain vers cette IP."
  value       = module.lb_frontend.lb_ip_address
}

output "frontend_url" {
  description = "URL HTTPS publique du frontend via le Load Balancer."
  value       = module.lb_frontend.lb_url
}

output "api_lb_ip_address" {
  description = "IP statique du Load Balancer API — créer un enregistrement DNS A pour api_domain vers cette IP."
  value       = module.lb_iap.lb_ip_address
}

output "api_url" {
  description = "URL HTTPS publique de l'API via le Load Balancer."
  value       = module.lb_iap.lb_url
}
