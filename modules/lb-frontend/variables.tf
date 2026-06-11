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
  description = "Nom du service Cloud Run frontend"
  type        = string
}

variable "frontend_domain" {
  description = "Nom de domaine personnalisé du frontend (ex: my-bar.fr)"
  type        = string
}

variable "waf_preview" {
  description = "Si true, les règles OWASP (SQLi/XSS) sont en mode preview (loggées, non bloquantes)."
  type        = bool
  default     = true
}

variable "enable_cdn" {
  description = "Active Cloud CDN sur le backend service frontend (cache des assets statiques)."
  type        = bool
  default     = false
}

variable "log_sample_rate" {
  description = "Taux d'échantillonnage des logs de requêtes du LB (et donc des matches Cloud Armor). 1.0 = 100% (utile pour observer OWASP en preview), à baisser en prod pour le volume/coût."
  type        = number
  default     = 1.0
}
