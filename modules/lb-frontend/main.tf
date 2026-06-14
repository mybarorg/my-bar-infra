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
  security_policy       = module.armor.security_policy_id
  enable_cdn            = var.enable_cdn

  # Logs de requêtes du LB -> indispensable pour voir les matches Cloud Armor (OWASP en preview)
  log_config {
    enable      = true
    sample_rate = var.log_sample_rate
  }

  dynamic "cdn_policy" {
    for_each = var.enable_cdn ? [1] : []
    content {
      cache_mode        = "CACHE_ALL_STATIC"
      client_ttl        = 3600
      default_ttl       = 3600
      max_ttl           = 86400
      negative_caching  = true
      serve_while_stale = 86400

      # Requis par le provider dès qu'un bloc cdn_policy est présent : définit la
      # clé de cache. On inclut host/protocole/query-string (SPA statique servie
      # derrière le domaine custom).
      cache_key_policy {
        include_host         = true
        include_protocol     = true
        include_query_string = true
      }
    }
  }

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

# Politique TLS — impose TLS 1.2+ et un profil de chiffrement moderne
resource "google_compute_ssl_policy" "frontend" {
  name            = "my-bar-frontend-ssl-policy-${var.env}"
  profile         = "MODERN"
  min_tls_version = "TLS_1_2"
}

# HTTPS Proxy
resource "google_compute_target_https_proxy" "frontend" {
  name             = "my-bar-frontend-https-proxy-${var.env}"
  url_map          = google_compute_url_map.frontend.id
  ssl_certificates = [google_compute_managed_ssl_certificate.frontend.id]
  ssl_policy       = google_compute_ssl_policy.frontend.id
}

# Forwarding Rule — expose le LB sur le port 443
resource "google_compute_global_forwarding_rule" "frontend" {
  name                  = "my-bar-frontend-forwarding-rule-${var.env}"
  target                = google_compute_target_https_proxy.frontend.id
  port_range            = "443"
  ip_address            = google_compute_global_address.frontend_lb_ip.address
  load_balancing_scheme = "EXTERNAL_MANAGED"
}

# Redirection HTTP -> HTTPS
resource "google_compute_url_map" "frontend_https_redirect" {
  name = "my-bar-frontend-https-redirect-${var.env}"

  default_url_redirect {
    https_redirect         = true
    redirect_response_code = "MOVED_PERMANENTLY_DEFAULT"
    strip_query            = false
  }
}

resource "google_compute_target_http_proxy" "frontend" {
  name    = "my-bar-frontend-http-proxy-${var.env}"
  url_map = google_compute_url_map.frontend_https_redirect.id
}

resource "google_compute_global_forwarding_rule" "frontend_http" {
  name                  = "my-bar-frontend-http-forwarding-rule-${var.env}"
  target                = google_compute_target_http_proxy.frontend.id
  port_range            = "80"
  ip_address            = google_compute_global_address.frontend_lb_ip.address
  load_balancing_scheme = "EXTERNAL_MANAGED"
}
