variable "project_id" {
  type = string
}

variable "service_name" {
  description = "Name of the Cloud Run service and Artifact Registry repository."
  type        = string
}

variable "manage_artifact_registry" {
  description = "DÉPRÉCIÉ / no-op : le dépôt backend est désormais le dépôt partagé `my-bar-backend` géré par bootstrap. Le module ne crée plus de dépôt par-environnement (cf. bloc `removed` dans main.tf). Conservée pour ne pas casser les appels existants."
  type        = bool
  default     = false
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

variable "cloudsql_private_ip" {
  description = "IP privée de Cloud SQL. Si renseignée, le backend s'y connecte directement en TCP via le VPC egress et le socket Cloud SQL n'est pas monté. Vide => connexion par socket Unix (proxy intégré)."
  type        = string
  default     = ""
}

variable "use_private_db" {
  description = <<-EOT
    Force le mode de connexion DB (true = IP privée TCP, false = socket Unix), connu au plan.
    À renseigner explicitement quand `cloudsql_private_ip` provient d'un attribut calculé
    (ex. `module.database.private_ip_address`) qui peut être `(known after apply)`. Sinon le
    booléen de bascule devient inconnu au plan et pilote des `dynamic` blocks (volumes,
    volume_mounts) + un ternaire d'env -> erreur "inconsistent final plan" à l'apply.
    null => bascule dérivée de `cloudsql_private_ip != ""` (rétro-compatible).
  EOT
  type        = bool
  default     = null
}

variable "db_ssl_enabled" {
  description = "Active le TLS Postgres côté app (DATABASE_SSL_ENABLED). Requis en connexion IP privée directe vers une instance ENCRYPTED_ONLY. Inutile via le socket/proxy."
  type        = bool
  default     = false
}

variable "db_reject_unauthorized" {
  description = "Si true, l'app vérifie le certificat serveur Postgres. À laisser false en IP privée (l'hôte est une IP => verify-full impossible), équivalent au mode sslmode=require."
  type        = bool
  default     = false
}

variable "vpc_network_name" {
  description = "Optional VPC network name used for Direct VPC egress."
  type        = string
  default     = ""
}

variable "vpc_subnetwork_name" {
  description = "Optional VPC subnetwork name used for Direct VPC egress."
  type        = string
  default     = ""
}

variable "vpc_egress_setting" {
  description = "Cloud Run VPC egress setting when Direct VPC egress is enabled."
  type        = string
  default     = "private-ranges-only"
}

variable "deletion_protection" {
  description = "Protection contre la suppression du service (true conseillé en prod)."
  type        = bool
  default     = false
}

variable "min_instances" {
  description = "Minimum number of Cloud Run instances kept warm."
  type        = number
  default     = 0
}

variable "max_instances" {
  description = "Maximum number of Cloud Run instances the service can scale to."
  type        = number
  default     = 100
}

variable "cpu_limit" {
  description = "CPU limit per Cloud Run instance (e.g. \"1000m\", \"2\")."
  type        = string
  default     = "1000m"
}

variable "memory_limit" {
  description = "Memory limit per Cloud Run instance (e.g. \"512Mi\", \"1Gi\")."
  type        = string
  default     = "512Mi"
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
  type        = string
}

variable "app_debug" {
  description = "variable d'environnement d'activation du debugging"
  type        = bool
  default     = false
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
