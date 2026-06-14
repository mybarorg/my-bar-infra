resource "google_sql_database_instance" "instance" {
  name             = var.instance_name
  database_version = "POSTGRES_15"
  region           = var.region

  settings {
    tier              = var.tier
    availability_type = var.availability_type

    ip_configuration {
      ipv4_enabled    = var.ipv4_enabled
      private_network = var.private_network != "" ? var.private_network : null
      ssl_mode        = var.ssl_mode
    }

    backup_configuration {
      enabled                        = var.backup_enabled
      point_in_time_recovery_enabled = var.point_in_time_recovery_enabled
    }

    # Authentification IAM base de données (connecteur Cloud SQL + auth IAM).
    dynamic "database_flags" {
      for_each = var.iam_database_authentication ? [1] : []
      content {
        name  = "cloudsql.iam_authentication"
        value = "on"
      }
    }
  }

  deletion_protection = var.deletion_protection
}

resource "google_sql_database" "database" {
  name     = var.db_name
  instance = google_sql_database_instance.instance.name
}

# Utilisateur "classique" (mot de passe) — conservé pour l'admin/superuser et le
# fallback. L'app peut s'authentifier via lui (password) ou via le SA (IAM).
resource "google_sql_user" "users" {
  name     = var.db_user
  instance = google_sql_database_instance.instance.name
  password = var.db_password
}

# Utilisateur IAM (service account) : l'app s'y connecte sans mot de passe via le
# connecteur Cloud SQL (authType IAM). Le nom = email du SA SANS le suffixe
# `.gserviceaccount.com` (convention Cloud SQL).
resource "google_sql_user" "iam_sa" {
  count    = var.iam_service_account_email != "" ? 1 : 0
  name     = trimsuffix(var.iam_service_account_email, ".gserviceaccount.com")
  instance = google_sql_database_instance.instance.name
  type     = "CLOUD_IAM_SERVICE_ACCOUNT"
}
