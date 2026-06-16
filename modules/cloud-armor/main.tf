resource "google_compute_security_policy" "this" {
  name = var.name
  type = var.type

  # Règles spécifiques à l'environnement (throttle, allow/deny par chemin/IP, ban...)
  dynamic "rule" {
    for_each = var.custom_rules
    content {
      priority    = rule.value.priority
      action      = rule.value.action
      description = rule.value.description

      match {
        versioned_expr = rule.value.src_ip_ranges != null ? "SRC_IPS_V1" : null

        dynamic "config" {
          for_each = rule.value.src_ip_ranges != null ? [rule.value.src_ip_ranges] : []
          content {
            src_ip_ranges = config.value
          }
        }

        dynamic "expr" {
          for_each = rule.value.expression != null ? [rule.value.expression] : []
          content {
            expression = expr.value
          }
        }
      }

      dynamic "rate_limit_options" {
        for_each = rule.value.rate_limit != null ? [rule.value.rate_limit] : []
        content {
          conform_action = rate_limit_options.value.conform_action
          exceed_action  = rate_limit_options.value.exceed_action
          enforce_on_key = rate_limit_options.value.enforce_on_key

          rate_limit_threshold {
            count        = rate_limit_options.value.threshold_count
            interval_sec = rate_limit_options.value.threshold_interval
          }

          ban_duration_sec = rate_limit_options.value.ban_duration_sec

          dynamic "ban_threshold" {
            for_each = rate_limit_options.value.ban_threshold_count != null ? [1] : []
            content {
              count        = rate_limit_options.value.ban_threshold_count
              interval_sec = rate_limit_options.value.ban_threshold_interval
            }
          }
        }
      }
    }
  }

  # OWASP CRS — SQL injection (preview par défaut, à activer après observation des logs)
  dynamic "rule" {
    for_each = var.enable_owasp ? [1] : []
    content {
      priority    = 4000
      action      = "deny(403)"
      description = "OWASP CRS : SQL injection"
      preview     = var.waf_preview
      match {
        expr {
          expression = "evaluatePreconfiguredWaf('sqli-v33-stable', {'sensitivity': ${var.owasp_sqli_sensitivity}})"
        }
      }
    }
  }

  # OWASP CRS — Cross-site scripting (preview par défaut)
  dynamic "rule" {
    for_each = var.enable_owasp ? [1] : []
    content {
      priority    = 4100
      action      = "deny(403)"
      description = "OWASP CRS : XSS"
      preview     = var.waf_preview
      match {
        expr {
          expression = "evaluatePreconfiguredWaf('xss-v33-stable', {'sensitivity': ${var.owasp_xss_sensitivity}})"
        }
      }
    }
  }

  # Règle par défaut : autoriser tout le reste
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
