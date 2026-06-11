locals {
  vpn_ip_check = join(" || ", [
    for cidr in var.vpn_cidr_ranges : "inIpRange(origin.ip, '${cidr}')"
  ])
}

module "armor" {
  source      = "../cloud-armor"
  name        = "admin-vpn-only-${var.env}"
  waf_preview = var.waf_preview

  custom_rules = [
    {
      priority    = 1000
      action      = "allow"
      description = "Autoriser les IPs VPN sur les routes /admin"
      expression  = "request.path.matches('/admin.*') && (${local.vpn_ip_check})"
    },
    {
      priority    = 2000
      action      = "deny(403)"
      description = "Bloquer l'accès /admin depuis les IPs hors VPN"
      expression  = "request.path.matches('/admin.*')"
    },
    {
      priority    = 3000
      action      = "rate_based_ban"
      description = "Rate limiting anti brute-force sur /auth"
      expression  = "request.path.matches('/auth.*')"
      rate_limit = {
        conform_action         = "allow"
        exceed_action          = "deny(429)"
        enforce_on_key         = "IP"
        threshold_count        = 20
        threshold_interval     = 60
        ban_duration_sec       = 600
        ban_threshold_count    = 40
        ban_threshold_interval = 120
      }
    }
  ]
}

# Préserve l'état existant : la politique était définie en propre dans ce module
moved {
  from = google_compute_security_policy.admin_vpn_only
  to   = module.armor.google_compute_security_policy.this
}
