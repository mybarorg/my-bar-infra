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
  security_policy       = module.armor.security_policy_id

  # Logs de requêtes du LB -> indispensable pour voir les matches Cloud Armor (OWASP en preview)
  log_config {
    enable      = true
    sample_rate = var.log_sample_rate
  }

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

# Politique TLS — impose TLS 1.2+ et un profil de chiffrement moderne
resource "google_compute_ssl_policy" "backend" {
  name            = "my-bar-backend-ssl-policy-${var.env}"
  profile         = "MODERN"
  min_tls_version = "TLS_1_2"
}

# HTTPS Proxy
resource "google_compute_target_https_proxy" "backend" {
  name             = "my-bar-backend-https-proxy-${var.env}"
  url_map          = google_compute_url_map.backend.id
  ssl_certificates = [google_compute_managed_ssl_certificate.backend.id]
  ssl_policy       = google_compute_ssl_policy.backend.id
}

# Forwarding Rule — expose le LB sur le port 443
resource "google_compute_global_forwarding_rule" "backend" {
  name                  = "my-bar-backend-forwarding-rule-${var.env}"
  target                = google_compute_target_https_proxy.backend.id
  port_range            = "443"
  ip_address            = google_compute_global_address.lb_ip.address
  load_balancing_scheme = "EXTERNAL_MANAGED"
}

# Redirection HTTP -> HTTPS
resource "google_compute_url_map" "backend_https_redirect" {
  name = "my-bar-backend-https-redirect-${var.env}"

  default_url_redirect {
    https_redirect         = true
    redirect_response_code = "MOVED_PERMANENTLY_DEFAULT"
    strip_query            = false
  }
}

resource "google_compute_target_http_proxy" "backend" {
  name    = "my-bar-backend-http-proxy-${var.env}"
  url_map = google_compute_url_map.backend_https_redirect.id
}

resource "google_compute_global_forwarding_rule" "backend_http" {
  name                  = "my-bar-backend-http-forwarding-rule-${var.env}"
  target                = google_compute_target_http_proxy.backend.id
  port_range            = "80"
  ip_address            = google_compute_global_address.lb_ip.address
  load_balancing_scheme = "EXTERNAL_MANAGED"
}
