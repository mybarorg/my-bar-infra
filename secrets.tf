resource "google_secret_manager_secret" "db_password" {
  secret_id = "db-password-${terraform.workspace}"
  replication {
    auto {}
  }
}

resource "google_secret_manager_secret" "redis_password" {
  secret_id = "redis-password-${terraform.workspace}"
  replication {
    auto {}
  }
}

resource "google_secret_manager_secret" "auth_jwt_secret" {
  secret_id = "auth-jwt-secret-${terraform.workspace}"
  replication {
    auto {}
  }
}

resource "google_secret_manager_secret" "auth_refresh_secret" {
  secret_id = "auth-refresh-secret-${terraform.workspace}"
  replication {
    auto {}
  }
}

resource "google_secret_manager_secret" "auth_forgot_secret" {
  secret_id = "auth-forgot-secret-${terraform.workspace}"
  replication {
    auto {}
  }
}

resource "google_secret_manager_secret" "auth_confirm_email_secret" {
  secret_id = "auth-confirm-email-secret-${terraform.workspace}"
  replication {
    auto {}
  }
}

resource "google_secret_manager_secret" "admin_session_secret" {
  secret_id = "admin-session-secret-${terraform.workspace}"
  replication {
    auto {}
  }
}

resource "google_secret_manager_secret" "admin_cookie_password" {
  secret_id = "admin-cookie-password-${terraform.workspace}"
  replication {
    auto {}
  }
}
