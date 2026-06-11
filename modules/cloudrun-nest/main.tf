resource "google_artifact_registry_repository" "nest_repo" {
  location      = var.region
  repository_id = var.service_name
  description   = "Repository for the NestJS backend"
  format        = "DOCKER"
}

locals {
  # Connexion à Cloud SQL : IP privée directe via VPC egress (prod) sinon socket Unix
  # via le proxy intégré (dev). On n'active jamais les deux chemins simultanément.
  use_private_db = var.cloudsql_private_ip != ""

  cloud_run_annotations = merge(
    {
      "run.googleapis.com/ingress"       = var.ingress_mode
      "autoscaling.knative.dev/minScale" = tostring(var.min_instances)
      "autoscaling.knative.dev/maxScale" = tostring(var.max_instances)
    },
    local.use_private_db ? {} : {
      "run.googleapis.com/cloudsql-instances" = var.cloudsql_instance_connection_name
    },
    var.vpc_network_name != "" && var.vpc_subnetwork_name != "" ? {
      "run.googleapis.com/network-interfaces" = jsonencode([
        {
          network    = var.vpc_network_name
          subnetwork = var.vpc_subnetwork_name
        }
      ])
      "run.googleapis.com/vpc-access-egress" = var.vpc_egress_setting
    } : {}
  )
}

resource "google_cloud_run_service" "backend" {
  name     = var.service_name
  location = var.region

  template {
    metadata {
      annotations = local.cloud_run_annotations
    }
    spec {
      service_account_name = var.runtime_service_account_email
      containers {
        image = var.image_name
        ports {
          container_port = 3000
        }
        resources {
          limits = {
            cpu    = var.cpu_limit
            memory = var.memory_limit
          }
        }
        env {
          name  = "DATABASE_HOST"
          value = local.use_private_db ? var.cloudsql_private_ip : "/cloudsql/${var.cloudsql_instance_connection_name}"
        }
        env {
          name  = "DATABASE_PORT"
          value = "5432"
        }
        env {
          name  = "DATABASE_USERNAME"
          value = var.db_user
        }
        env {
          name = "DATABASE_PASSWORD"
          value_from {
            secret_key_ref {
              name = var.db_password_secret_name
              key  = "latest"
            }
          }
        }
        env {
          name  = "DATABASE_NAME"
          value = var.db_name
        }
        env {
          name  = "DATABASE_TYPE"
          value = "postgres"
        }
        # Connexion TLS à Postgres. Requis en IP privée directe (Cloud SQL ENCRYPTED_ONLY).
        # reject_unauthorized=false => mode "require" (pas de vérif du certif, l'hôte étant une IP).
        env {
          name  = "DATABASE_SSL_ENABLED"
          value = tostring(var.db_ssl_enabled)
        }
        env {
          name  = "DATABASE_REJECT_UNAUTHORIZED"
          value = tostring(var.db_reject_unauthorized)
        }
        env {
          name  = "REDIS_HOST"
          value = var.redis_host
        }
        env {
          name  = "REDIS_PORT"
          value = var.redis_port
        }
        env {
          name = "REDIS_PASSWORD"
          value_from {
            secret_key_ref {
              name = var.redis_password_secret_name
              key  = "latest"
            }
          }
        }
        env {
          name  = "REDIS_TLS_ENABLED"
          value = var.redis_tls_enabled
        }
        env {
          name  = "ADMIN_JS_SKIP_BUNDLE"
          value = "true"
        }
        env {
          name = "AUTH_JWT_SECRET"
          value_from {
            secret_key_ref {
              name = var.auth_jwt_secret_name
              key  = "latest"
            }
          }
        }
        env {
          name  = "AUTH_JWT_TOKEN_EXPIRES_IN"
          value = var.auth_jwt_token_expires_in
        }
        env {
          name = "AUTH_REFRESH_SECRET"
          value_from {
            secret_key_ref {
              name = var.auth_refresh_secret_name
              key  = "latest"
            }
          }
        }
        env {
          name  = "AUTH_REFRESH_TOKEN_EXPIRES_IN"
          value = var.auth_refresh_token_expires_in
        }
        env {
          name = "AUTH_FORGOT_SECRET"
          value_from {
            secret_key_ref {
              name = var.auth_forgot_secret_name
              key  = "latest"
            }
          }
        }
        env {
          name  = "AUTH_FORGOT_TOKEN_EXPIRES_IN"
          value = var.auth_forgot_token_expires_in
        }
        env {
          name = "AUTH_CONFIRM_EMAIL_SECRET"
          value_from {
            secret_key_ref {
              name = var.auth_confirm_email_secret_name
              key  = "latest"
            }
          }
        }
        env {
          name  = "AUTH_CONFIRM_EMAIL_TOKEN_EXPIRES_IN"
          value = var.auth_confirm_email_token_expires_in
        }
        env {
          name = "ADMIN_SESSION_SECRET"
          value_from {
            secret_key_ref {
              name = var.admin_session_secret_name
              key  = "latest"
            }
          }
        }
        env {
          name = "ADMIN_COOKIE_PASSWORD"
          value_from {
            secret_key_ref {
              name = var.admin_cookie_password_name
              key  = "latest"
            }
          }
        }
        env {
          name  = "GCP_BUCKET_NAME"
          value = var.storage_bucket_name
        }
        env {
          name  = "GCP_APK_BUCKET"
          value = var.apk_bucket_name
        }
        env {
          name  = "GCP_PROJECT_ID"
          value = var.project_id
        }
        env {
          name  = "GOOGLE_CLIENT_ID"
          value = var.google_client_id
        }
        # Add other necessary env vars here, e.g. NODE_ENV
        env {
          name  = "APP_CORS_ORIGIN"
          value = var.app_cors_origin
        }
        env {
          name  = "NODE_ENV"
          value = "production"
        }
        env {
          name  = "MAIL_HOST"
          value = var.mail_host
        }
        env {
          name  = "MAIL_PORT"
          value = var.mail_port
        }
        env {
          name  = "MAIL_USER"
          value = var.mail_user
        }
        env {
          name = "MAIL_PASSWORD"
          value_from {
            secret_key_ref {
              name = var.mail_password_secret_name
              key  = "latest"
            }
          }
        }
        env {
          name  = "MAIL_IGNORE_TLS"
          value = var.mail_ignore_tls
        }
        env {
          name  = "MAIL_SECURE"
          value = var.mail_secure
        }
        env {
          name  = "MAIL_REQUIRE_TLS"
          value = var.mail_require_tls
        }
        env {
          name  = "MAIL_DEFAULT_EMAIL"
          value = var.mail_default_email
        }
        env {
          name  = "MAIL_DEFAULT_NAME"
          value = var.mail_default_name
        }
        env {
          name  = "MAIL_CLIENT_PORT"
          value = var.mail_client_port
        }
        env {
          name  = "SENTRY_DSN"
          value = var.sentry_dsn
        }
        env {
          name  = "SENTRY_ENVIRONMENT"
          value = var.sentry_environment
        }
        env {
          name  = "QR_CODE_METHOD"
          value = var.qr_code_method
        }
        env {
          name  = "APP_URL"
          value = var.app_url
        }
        env {
          name  = "APP_DEBUG"
          value = var.app_debug
        }
      }
    }
  }

  traffic {
    percent         = 100
    latest_revision = true
  }

  lifecycle {
    ignore_changes = [
      template[0].spec[0].containers[0].image,
      template[0].metadata[0].annotations["run.googleapis.com/client-name"],
      template[0].metadata[0].annotations["run.googleapis.com/client-version"]
    ]
  }
}

locals {
  # Prefer map input to keep deterministic for_each keys at plan time.
  resolved_storage_bucket_member_map = length(var.storage_bucket_member_map) > 0 ? var.storage_bucket_member_map : {
    for member in var.storage_bucket_members : member => member
  }
}

resource "google_storage_bucket_iam_member" "backend_access" {
  for_each = local.resolved_storage_bucket_member_map
  bucket   = var.storage_bucket_name
  role     = "roles/storage.objectUser"
  member   = each.value
}

# Optional public access
resource "google_cloud_run_service_iam_member" "public_invoker" {
  count    = var.allow_unauthenticated ? 1 : 0
  service  = google_cloud_run_service.backend.name
  location = var.region
  role     = "roles/run.invoker"
  member   = "allUsers"
}

resource "google_cloud_run_service_iam_member" "authorized_invoker" {
  for_each = toset(var.invoker_members)
  service  = google_cloud_run_service.backend.name
  location = var.region
  role     = "roles/run.invoker"
  member   = each.value
}

output "cloud_run_url" {
  value       = google_cloud_run_service.backend.status[0].url
  description = "Public URL of the backend Cloud Run service"
}

output "service_name" {
  value       = google_cloud_run_service.backend.name
  description = "Name of the backend Cloud Run service"
}
