variable "name" {
  description = "Nom de la politique Cloud Armor."
  type        = string
}

variable "type" {
  description = "Type de politique Cloud Armor."
  type        = string
  default     = "CLOUD_ARMOR"
}

variable "waf_preview" {
  description = "Si true, les règles OWASP (SQLi/XSS) sont en mode preview (loggées, non bloquantes)."
  type        = bool
  default     = true
}

variable "enable_owasp" {
  description = "Active les règles préconfigurées OWASP CRS (SQL injection + XSS)."
  type        = bool
  default     = true
}

variable "owasp_sqli_sensitivity" {
  description = "Niveau de sensibilité de la règle préconfigurée SQLi (sqli-v33-stable). 0 = désactivée, 1 = paranoia min (moins de faux positifs), 4 = max (défaut GCP). Baissé à 1 suite aux faux positifs observés sur l'API."
  type        = number
  default     = 1
  validation {
    condition     = var.owasp_sqli_sensitivity >= 0 && var.owasp_sqli_sensitivity <= 4
    error_message = "owasp_sqli_sensitivity doit être compris entre 0 et 4."
  }
}

variable "owasp_xss_sensitivity" {
  description = "Niveau de sensibilité de la règle préconfigurée XSS (xss-v33-stable). 0-4. Laissé à 4 (aucun faux positif observé)."
  type        = number
  default     = 4
  validation {
    condition     = var.owasp_xss_sensitivity >= 0 && var.owasp_xss_sensitivity <= 4
    error_message = "owasp_xss_sensitivity doit être compris entre 0 et 4."
  }
}

variable "custom_rules" {
  description = <<-EOT
    Règles spécifiques à l'environnement (rate limiting, allow/deny par chemin ou IP).
    Pour chaque règle, renseigner soit `src_ip_ranges` (match par plages d'IP),
    soit `expression` (match par expression CEL), mais pas les deux.
    `rate_limit` est optionnel ; ses champs `ban_*` ne sont utilisés que pour
    une action `rate_based_ban`.
  EOT
  type = list(object({
    priority      = number
    action        = string
    description   = string
    src_ip_ranges = optional(list(string))
    expression    = optional(string)
    rate_limit = optional(object({
      conform_action         = string
      exceed_action          = string
      enforce_on_key         = string
      threshold_count        = number
      threshold_interval     = number
      ban_duration_sec       = optional(number)
      ban_threshold_count    = optional(number)
      ban_threshold_interval = optional(number)
    }))
  }))
  default = []
}
