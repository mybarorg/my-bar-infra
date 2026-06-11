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
