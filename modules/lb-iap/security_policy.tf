locals {
  vpn_ip_check = join(" || ", [
    for cidr in var.vpn_cidr_ranges : "inIpRange(origin.ip, '${cidr}')"
  ])
}

resource "google_compute_security_policy" "admin_vpn_only" {
  name = "admin-vpn-only-${var.env}"
  type = "CLOUD_ARMOR"

  rule {
    priority    = 1000
    action      = "allow"
    description = "Autoriser les IPs VPN sur les routes /admin"
    match {
      expr {
        expression = "request.path.matches('/admin.*') && (${local.vpn_ip_check})"
      }
    }
  }

  rule {
    priority    = 2000
    action      = "deny(403)"
    description = "Bloquer l'accès /admin depuis les IPs hors VPN"
    match {
      expr {
        expression = "request.path.matches('/admin.*')"
      }
    }
  }

  rule {
    priority    = 2147483647
    action      = "allow"
    description = "Règle par défaut : autoriser tout le reste"
    match {
      versioned_expr = "SRC_IPS_V1"
      config {
        src_ip_ranges = ["*"]
      }
    }
  }
}
