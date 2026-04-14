resource "google_secret_manager_secret" "db_password" {
  secret_id = "db-password-prod"
  replication {
    auto {}
  }
}

resource "google_secret_manager_secret" "redis_password" {
  secret_id = "redis-password-prod"
  replication {
    auto {}
  }
}

resource "google_secret_manager_secret" "auth_jwt_secret" {
  secret_id = "auth-jwt-secret-prod"
  replication {
    auto {}
  }
}

resource "google_secret_manager_secret" "auth_refresh_secret" {
  secret_id = "auth-refresh-secret-prod"
  replication {
    auto {}
  }
}

resource "google_secret_manager_secret" "auth_forgot_secret" {
  secret_id = "auth-forgot-secret-prod"
  replication {
    auto {}
  }
}

resource "google_secret_manager_secret" "auth_confirm_email_secret" {
  secret_id = "auth-confirm-email-secret-prod"
  replication {
    auto {}
  }
}

resource "google_secret_manager_secret" "admin_session_secret" {
  secret_id = "admin-session-secret-prod"
  replication {
    auto {}
  }
}

resource "google_secret_manager_secret" "admin_cookie_password" {
  secret_id = "admin-cookie-password-prod"
  replication {
    auto {}
  }
}

resource "random_password" "db_password" {
  length  = 32
  special = true

  keepers = {
    rotation_version = var.db_password_rotation_version
  }
}

resource "random_password" "redis_password" {
  length  = 32
  special = true
}

resource "random_password" "auth_jwt_secret" {
  length  = 48
  special = true
}

resource "random_password" "auth_refresh_secret" {
  length  = 48
  special = true
}

resource "random_password" "auth_forgot_secret" {
  length  = 48
  special = true
}

resource "random_password" "auth_confirm_email_secret" {
  length  = 48
  special = true
}

resource "random_password" "admin_session_secret" {
  length  = 48
  special = true
}

resource "random_password" "admin_cookie_password" {
  length  = 48
  special = true
}

resource "google_secret_manager_secret" "mail_password" {
  secret_id = "mail-password-prod"
  replication {
    auto {}
  }
}

resource "random_password" "mail_password" {
  length  = 32
  special = false
}

resource "google_secret_manager_secret_version" "mail_password" {
  secret      = google_secret_manager_secret.mail_password.id
  secret_data = random_password.mail_password.result
}

resource "google_secret_manager_secret_version" "db_password" {
  secret      = google_secret_manager_secret.db_password.id
  secret_data = random_password.db_password.result
}

resource "google_secret_manager_secret_version" "redis_password" {
  secret      = google_secret_manager_secret.redis_password.id
  secret_data = random_password.redis_password.result
}

resource "google_secret_manager_secret_version" "auth_jwt_secret" {
  secret      = google_secret_manager_secret.auth_jwt_secret.id
  secret_data = random_password.auth_jwt_secret.result
}

resource "google_secret_manager_secret_version" "auth_refresh_secret" {
  secret      = google_secret_manager_secret.auth_refresh_secret.id
  secret_data = random_password.auth_refresh_secret.result
}

resource "google_secret_manager_secret_version" "auth_forgot_secret" {
  secret      = google_secret_manager_secret.auth_forgot_secret.id
  secret_data = random_password.auth_forgot_secret.result
}

resource "google_secret_manager_secret_version" "auth_confirm_email_secret" {
  secret      = google_secret_manager_secret.auth_confirm_email_secret.id
  secret_data = random_password.auth_confirm_email_secret.result
}

resource "google_secret_manager_secret_version" "admin_session_secret" {
  secret      = google_secret_manager_secret.admin_session_secret.id
  secret_data = random_password.admin_session_secret.result
}

resource "google_secret_manager_secret_version" "admin_cookie_password" {
  secret      = google_secret_manager_secret.admin_cookie_password.id
  secret_data = random_password.admin_cookie_password.result
}

locals {
  backend_secret_ids = {
    db_password        = google_secret_manager_secret.db_password.secret_id
    redis_password     = google_secret_manager_secret.redis_password.secret_id
    auth_jwt_secret    = google_secret_manager_secret.auth_jwt_secret.secret_id
    auth_refresh       = google_secret_manager_secret.auth_refresh_secret.secret_id
    auth_forgot        = google_secret_manager_secret.auth_forgot_secret.secret_id
    auth_confirm_email = google_secret_manager_secret.auth_confirm_email_secret.secret_id
    admin_session      = google_secret_manager_secret.admin_session_secret.secret_id
    admin_cookie       = google_secret_manager_secret.admin_cookie_password.secret_id
    mail_password      = google_secret_manager_secret.mail_password.secret_id
  }
}

resource "google_secret_manager_secret_iam_member" "backend_secret_access" {
  for_each  = local.backend_secret_ids
  secret_id = each.value
  role      = "roles/secretmanager.secretAccessor"
  member    = "serviceAccount:${google_service_account.backend_runtime.email}"
}
