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
