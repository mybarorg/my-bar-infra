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
