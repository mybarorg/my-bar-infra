# IP globale statique pour le Load Balancer frontend
resource "google_compute_global_address" "frontend_lb_ip" {
  name = "my-bar-frontend-lb-ip-${var.env}"
}

# Serverless NEG pointant vers le service Cloud Run frontend
resource "google_compute_region_network_endpoint_group" "frontend_neg" {
  name                  = "frontend-neg-${var.env}"
  network_endpoint_type = "SERVERLESS"
  region                = var.region

  cloud_run {
    service = var.cloud_run_service_name
  }
}

# Backend Service
resource "google_compute_backend_service" "frontend" {
  name                  = "my-bar-frontend-service-${var.env}"
  protocol              = "HTTPS"
  load_balancing_scheme = "EXTERNAL_MANAGED"

  backend {
    group = google_compute_region_network_endpoint_group.frontend_neg.id
  }
}

# URL Map — route tout le trafic vers le frontend service
resource "google_compute_url_map" "frontend" {
  name            = "my-bar-frontend-url-map-${var.env}"
  default_service = google_compute_backend_service.frontend.id
}

# Certificat SSL managé Google
resource "google_compute_managed_ssl_certificate" "frontend" {
  name = "my-bar-frontend-cert-${var.env}-${substr(md5(var.frontend_domain), 0, 6)}"

  managed {
    domains = [var.frontend_domain]
  }

  lifecycle {
    create_before_destroy = true
  }
}

# HTTPS Proxy
resource "google_compute_target_https_proxy" "frontend" {
  name             = "my-bar-frontend-https-proxy-${var.env}"
  url_map          = google_compute_url_map.frontend.id
  ssl_certificates = [google_compute_managed_ssl_certificate.frontend.id]
}

# Forwarding Rule — expose le LB sur le port 443
resource "google_compute_global_forwarding_rule" "frontend" {
  name                  = "my-bar-frontend-forwarding-rule-${var.env}"
  target                = google_compute_target_https_proxy.frontend.id
  port_range            = "443"
  ip_address            = google_compute_global_address.frontend_lb_ip.address
  load_balancing_scheme = "EXTERNAL_MANAGED"
}
