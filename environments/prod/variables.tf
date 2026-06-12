variable "project_id" {
  description = "The ID of the Google Cloud project"
  type        = string
}

variable "region" {
  description = "The Google Cloud region"
  type        = string
}

variable "image_name" {
  description = "Frontend Docker image reference used only for initial bootstrap of the Cloud Run service."
  type        = string
}

variable "backend_image_name" {
  description = "Backend Docker image reference used only for initial bootstrap of the Cloud Run service."
  type        = string
}

variable "db_name" {
  description = "The name of the database"
  type        = string
}

variable "db_tier" {
  description = "Cloud SQL machine tier for production."
  type        = string

  validation {
    condition     = !contains(["db-f1-micro", "db-g1-small"], var.db_tier)
    error_message = "Production Cloud SQL must not use shared-core tiers like db-f1-micro or db-g1-small."
  }
}

variable "db_user" {
  description = "The database user"
  type        = string
}

variable "db_password_rotation_version" {
  description = "Bump this value to rotate the generated DB password."
  type        = number
  default     = 1
}

variable "auth_jwt_token_expires_in" {
  description = "JWT Token Expiration"
  type        = string
}

variable "auth_refresh_token_expires_in" {
  description = "Refresh Token Expiration"
  type        = string
}

variable "auth_forgot_token_expires_in" {
  description = "Forgot Password Token Expiration"
  type        = string
}

variable "auth_confirm_email_token_expires_in" {
  description = "Confirm Email Token Expiration"
  type        = string
}

variable "app_cors_origin" {
  description = "CORS Origin"
  type        = string
}

variable "google_client_id" {
  description = "Google Client ID"
  type        = string
}

variable "allow_public_frontend" {
  description = "Allow unauthenticated access to frontend Cloud Run service."
  type        = bool
  default     = true
}

variable "allow_public_backend" {
  description = "Allow unauthenticated access to backend Cloud Run service."
  type        = bool
  default     = false
}

variable "allow_public_attachments_read" {
  description = "Allow public read access to attachments bucket."
  type        = bool
  default     = false
}

variable "backend_invoker_members" {
  description = "IAM members allowed to invoke backend service when not public."
  type        = list(string)
  default     = []
}

variable "alert_notification_channels" {
  description = "Monitoring notification channel IDs used for alert policies."
  type        = list(string)
}

variable "deployer_service_account_email" {
  description = "Email of the GitHub Actions deployer service account that deploys to Cloud Run."
  type        = string
}

variable "apply_service_account_email" {
  description = "Email du SA Terraform d'apply de cet environnement (actAs scopé sur les runtime SAs)."
  type        = string
}

variable "mail_host" {
  description = "SMTP host"
  type        = string

  validation {
    condition     = trimspace(var.mail_host) != "" && var.mail_host != "smtp.example.com"
    error_message = "Production SMTP host must be a real non-placeholder value."
  }
}

variable "mail_port" {
  description = "SMTP port"
  type        = string
}

variable "mail_user" {
  description = "SMTP user"
  type        = string

  validation {
    condition     = trimspace(var.mail_user) != ""
    error_message = "Production SMTP user must be set."
  }
}

variable "mail_ignore_tls" {
  description = "Ignore TLS for SMTP"
  type        = bool
}

variable "mail_secure" {
  description = "Use secure SMTP connection"
  type        = bool
}

variable "mail_require_tls" {
  description = "Require TLS for SMTP"
  type        = bool
}

variable "mail_default_email" {
  description = "Default sender email address"
  type        = string

  validation {
    condition     = trimspace(var.mail_default_email) != "" && !strcontains(var.mail_default_email, "example.com")
    error_message = "Production default sender email must be a real non-placeholder value."
  }
}

variable "mail_default_name" {
  description = "Default sender display name"
  type        = string
}

variable "mail_client_port" {
  description = "Mail client web UI port (e.g. Mailhog in dev)"
  type        = string
  default     = ""
}

variable "api_domain" {
  description = "Domaine personnalisé pour l'API backend"
  type        = string
}

variable "frontend_domain" {
  description = "Nom de domaine personnalisé pour le frontend"
  type        = string
}

variable "vpn_cidr_ranges" {
  description = "CIDRs des IPs de sortie VPN autorisées sur les routes /admin"
  type        = list(string)
}

variable "waf_preview" {
  description = "Si true, les règles OWASP (SQLi/XSS) Cloud Armor sont en mode preview (loggées, non bloquantes) sur les deux LB."
  type        = bool
  default     = true
}

variable "enable_cdn" {
  description = "Active Cloud CDN sur le LB frontend en production."
  type        = bool
  default     = true
}

variable "frontend_uptime_path" {
  description = "Chemin sondé par l'uptime check du frontend (doit renvoyer un 2xx)."
  type        = string
  default     = "/"
}

variable "api_uptime_path" {
  description = "Chemin sondé par l'uptime check de l'API (doit renvoyer un 2xx ; ex. un endpoint /health)."
  type        = string
  default     = "/"
}

variable "qr_code_method" {
  description = "méthode de chiffrement du qr code"
  type        = string
}

variable "app_url" {
  description = "backend url"
  type        = string
}

variable "app_debug" {
  description = "backend app debug status"
  type        = bool
}

variable "sentry_dsn" {
  description = "Sentry DSN for error tracking"
  type        = string
  default     = ""
}

variable "sentry_environment" {
  description = "Sentry environment name"
  type        = string
  default     = "prod"
}

variable "redis_memory_size_gb" {
  description = "Memorystore Redis capacity in GiB."
  type        = number
  default     = 1
}

variable "backend_min_instances" {
  description = "Minimum warm backend Cloud Run instances."
  type        = number
  default     = 1
}

variable "backend_max_instances" {
  description = "Maximum backend Cloud Run instances."
  type        = number
  default     = 10
}

variable "backend_cpu_limit" {
  description = "CPU limit per backend Cloud Run instance."
  type        = string
  default     = "1000m"
}

variable "backend_memory_limit" {
  description = "Memory limit per backend Cloud Run instance."
  type        = string
  default     = "1Gi"
}

variable "frontend_min_instances" {
  description = "Minimum warm frontend Cloud Run instances."
  type        = number
  default     = 1
}

variable "frontend_max_instances" {
  description = "Maximum frontend Cloud Run instances."
  type        = number
  default     = 5
}

variable "frontend_cpu_limit" {
  description = "CPU limit per frontend Cloud Run instance."
  type        = string
  default     = "1000m"
}

variable "frontend_memory_limit" {
  description = "Memory limit per frontend Cloud Run instance."
  type        = string
  default     = "512Mi"
}

variable "prod_private_network_name" {
  description = "Dedicated VPC network name for production private services."
  type        = string
  default     = "my-bar-prod-private"
}

variable "prod_private_subnetwork_name" {
  description = "Dedicated subnet name for production private services and Direct VPC egress."
  type        = string
  default     = "my-bar-prod-private-ew1"
}

variable "prod_private_subnetwork_cidr" {
  description = "CIDR block for the production private subnet used by Direct VPC egress."
  type        = string
  default     = "10.20.0.0/26"
}

variable "prod_redis_reserved_ip_range" {
  description = "Reserved CIDR block for Memorystore in the production private VPC."
  type        = string
  default     = "10.20.1.0/29"
}

variable "prod_private_services_range_name" {
  description = "Name of the reserved Private Service Access range used by Cloud SQL private IP."
  type        = string
  default     = "my-bar-prod-private-services"
}

variable "prod_private_services_cidr" {
  description = "First address of the Private Service Access block reserved for Cloud SQL (peered with servicenetworking)."
  type        = string
  default     = "10.20.128.0"
}

variable "prod_private_services_prefix_length" {
  description = "Prefix length of the Private Service Access block reserved for Cloud SQL."
  type        = number
  default     = 20
}
