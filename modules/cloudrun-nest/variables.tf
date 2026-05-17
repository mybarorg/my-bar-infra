variable "project_id" {
  type = string
}

variable "service_name" {
  description = "Name of the Cloud Run service and Artifact Registry repository."
  type        = string
}

variable "region" {
  type = string
}

variable "image_name" {
  type = string
}

variable "cloudsql_instance_connection_name" {
  type = string
}

variable "db_user" {
  type = string
}

variable "db_password_secret_name" {
  description = "Secret Manager secret id for DB password."
  type        = string
}

variable "db_name" {
  type = string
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

variable "redis_password_secret_name" {
  description = "Secret Manager secret id for Redis password."
  type        = string
}

variable "auth_jwt_secret_name" {
  description = "Secret Manager secret id for JWT secret."
  type        = string
}

variable "auth_jwt_token_expires_in" {
  type = string
}

variable "auth_refresh_secret_name" {
  description = "Secret Manager secret id for refresh token secret."
  type        = string
}

variable "auth_refresh_token_expires_in" {
  type = string
}

variable "auth_forgot_secret_name" {
  description = "Secret Manager secret id for forgot password secret."
  type        = string
}

variable "auth_forgot_token_expires_in" {
  type = string
}

variable "auth_confirm_email_secret_name" {
  description = "Secret Manager secret id for confirm email secret."
  type        = string
}


variable "auth_confirm_email_token_expires_in" {
  type = string
}

variable "admin_session_secret_name" {
  description = "Secret Manager secret id for admin session secret."
  type        = string
}

variable "admin_cookie_password_name" {
  description = "Secret Manager secret id for admin cookie password."
  type        = string
}

variable "storage_bucket_name" {
  type = string
}

variable "apk_bucket_name" {
  description = "GCS bucket name for Android APK builds. Empty disables the env var."
  type        = string
  default     = ""
}

variable "app_cors_origin" {
  description = "CORS origin"
  type        = string
}

variable "google_client_id" {
  description = "Google Client ID"
  type        = string
}

variable "runtime_service_account_email" {
  description = "Service account email used by Cloud Run backend."
  type        = string
}

variable "allow_unauthenticated" {
  description = "Whether to allow unauthenticated public access."
  type        = bool
  default     = false
}

variable "invoker_members" {
  description = "IAM members allowed to invoke backend when unauthenticated access is disabled."
  type        = list(string)
  default     = []
}

variable "storage_bucket_members" {
  description = "IAM members granted object-level access to the attachments bucket."
  type        = list(string)
  default     = []
}

variable "storage_bucket_member_map" {
  description = "IAM members granted object-level access to the attachments bucket with static keys for for_each."
  type        = map(string)
  default     = {}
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

variable "mail_password_secret_name" {
  description = "Secret Manager secret id for SMTP password."
  type        = string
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

variable "ingress_mode" {
  description = "Mode d'ingress Cloud Run : 'all' (public), 'internal-and-cloud-load-balancing', ou 'internal'"
  type        = string
  default     = "all"
}

variable "qr_code_method" {
  description = "Méthode de chiffrement du qr code"
  type        = string
  default     = "sha256"
}

variable "app_url" {
  description = "Url du backend nestJS"
  type = string
}

variable "app_debug" {
  description = "variable d'environnement d'activation du debugging"
  type = bool
  default = false
}

variable "sentry_dsn" {
  description = "Sentry DSN for error tracking"
  type        = string
  default     = ""
}

variable "sentry_environment" {
  description = "Sentry environment name (e.g. dev, prod)"
  type        = string
}

