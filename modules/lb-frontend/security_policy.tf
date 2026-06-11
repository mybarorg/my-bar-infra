module "armor" {
  source      = "../cloud-armor"
  name        = "my-bar-frontend-armor-${var.env}"
  waf_preview = var.waf_preview

  custom_rules = [
    {
      priority      = 1000
      action        = "throttle"
      description   = "Rate limiting général par IP"
      src_ip_ranges = ["*"]
      rate_limit = {
        conform_action     = "allow"
        exceed_action      = "deny(429)"
        enforce_on_key     = "IP"
        threshold_count    = 100
        threshold_interval = 60
      }
    }
  ]
}

# Préserve l'état existant : la politique était définie en propre dans ce module
moved {
  from = google_compute_security_policy.frontend
  to   = module.armor.google_compute_security_policy.this
}
