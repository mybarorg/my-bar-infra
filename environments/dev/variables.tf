variable "project_id" {
  description = "The ID of the Google Cloud project"
  type        = string
}

variable "region" {
  description = "The Google Cloud region"
  type        = string
}

variable "image_name" {
  description = "The name of the Frontend Docker image"
  type        = string
}

variable "backend_image_name" {
  description = "Docker image for NestJS backend"
  type        = string
}

variable "redis_host" {
  description = "Redis host"
  type        = string
}

variable "redis_port" {
  description = "Redis port"
  type        = string
}

variable "redis_tls_enabled" {
  description = "Redis TLS enabled"
  type        = bool
}

variable "db_name" {
  description = "The name of the database"
  type        = string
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
  default     = []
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
}

variable "mail_port" {
  description = "SMTP port"
  type        = string
}

variable "mail_user" {
  description = "SMTP user"
  type        = string
  default     = ""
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

variable "qr_code_method" {
  description = "Méthode de chiffrement du qr code"
  type        = string
  default     = "sha256"
}

variable "app_url" {
  description = "Url du backend NestJS"
  type        = string
}

variable "app_debug" {
  description = "Activation du debugging"
  type        = bool
  default     = false
}

variable "sentry_dsn" {
  description = "Sentry DSN for error tracking"
  type        = string
  default     = ""
}

variable "sentry_environment" {
  description = "Sentry environment name"
  type        = string
  default     = "dev"
}

variable "dev_private_network_name" {
  description = "Dedicated VPC network name for dev private services."
  type        = string
  default     = "my-bar-dev-private"
}

variable "dev_private_subnetwork_name" {
  description = "Dedicated subnet name for dev private services and Direct VPC egress."
  type        = string
  default     = "my-bar-dev-private-ew1"
}

variable "dev_private_subnetwork_cidr" {
  description = "CIDR block for the dev private subnet used by Direct VPC egress."
  type        = string
  default     = "10.30.0.0/26"
}

variable "dev_private_services_range_name" {
  description = "Name of the reserved Private Service Access range used by Cloud SQL private IP."
  type        = string
  default     = "my-bar-dev-private-services"
}

variable "dev_private_services_cidr" {
  description = "First address of the Private Service Access block reserved for Cloud SQL (peered with servicenetworking)."
  type        = string
  default     = "10.30.128.0"
}

variable "dev_private_services_prefix_length" {
  description = "Prefix length of the Private Service Access block reserved for Cloud SQL."
  type        = number
  default     = 20
}
