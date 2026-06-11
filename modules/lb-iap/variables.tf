variable "project_id" {
  type = string
}

variable "region" {
  type = string
}

variable "env" {
  type = string
}

variable "cloud_run_service_name" {
  description = "Nom du service Cloud Run backend"
  type        = string
}

variable "api_domain" {
  description = "Domaine personnalisé de l'API (ex: api.mybar.app)"
  type        = string
}

variable "vpn_cidr_ranges" {
  description = "CIDRs des IPs de sortie VPN autorisées sur les routes /admin"
  type        = list(string)
}

variable "waf_preview" {
  description = "Si true, les règles OWASP (SQLi/XSS) sont en mode preview (loggées, non bloquantes)."
  type        = bool
  default     = true
}

variable "log_sample_rate" {
  description = "Taux d'échantillonnage des logs de requêtes du LB (et donc des matches Cloud Armor). 1.0 = 100% (utile pour observer OWASP en preview), à baisser en prod pour le volume/coût."
  type        = number
  default     = 1.0
}
