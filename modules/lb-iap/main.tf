# IP globale statique pour le Load Balancer
resource "google_compute_global_address" "lb_ip" {
  name = "my-bar-backend-lb-ip-${var.env}"
}

# Serverless NEG pointant vers le service Cloud Run backend
resource "google_compute_region_network_endpoint_group" "backend_neg" {
  name                  = "backend-neg-${var.env}"
  network_endpoint_type = "SERVERLESS"
  region                = var.region

  cloud_run {
    service = var.cloud_run_service_name
  }
}

# Backend Service — Cloud Armor est attaché ici
resource "google_compute_backend_service" "backend" {
  name                  = "my-bar-backend-service-${var.env}"
  protocol              = "HTTPS"
  load_balancing_scheme = "EXTERNAL_MANAGED"
  security_policy       = google_compute_security_policy.admin_vpn_only.id

  backend {
    group = google_compute_region_network_endpoint_group.backend_neg.id
  }
}

# URL Map — route tout le trafic vers le backend service
resource "google_compute_url_map" "backend" {
  name            = "my-bar-backend-url-map-${var.env}"
  default_service = google_compute_backend_service.backend.id
}

# Certificat SSL managé Google (provisionné automatiquement)
resource "google_compute_managed_ssl_certificate" "backend" {
  name = "my-bar-backend-cert-${var.env}-${substr(md5(var.api_domain), 0, 6)}"

  managed {
    domains = [var.api_domain]
  }

  lifecycle {
    create_before_destroy = true
  }
}

# HTTPS Proxy
resource "google_compute_target_https_proxy" "backend" {
  name             = "my-bar-backend-https-proxy-${var.env}"
  url_map          = google_compute_url_map.backend.id
  ssl_certificates = [google_compute_managed_ssl_certificate.backend.id]
}

# Forwarding Rule — expose le LB sur le port 443
resource "google_compute_global_forwarding_rule" "backend" {
  name                  = "my-bar-backend-forwarding-rule-${var.env}"
  target                = google_compute_target_https_proxy.backend.id
  port_range            = "443"
  ip_address            = google_compute_global_address.lb_ip.address
  load_balancing_scheme = "EXTERNAL_MANAGED"
}
