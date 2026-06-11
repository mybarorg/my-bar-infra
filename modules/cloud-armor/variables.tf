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
