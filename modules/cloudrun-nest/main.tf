# Dépôts AR par-environnement (my-bar-backend-<env>) abandonnés au profit du dépôt
# partagé `my-bar-backend` géré par bootstrap ("build once, deploy everywhere").
# On retire l'éventuelle ancienne instance du state SANS détruire le dépôt réel : le
# déployeur n'a pas le droit `artifactregistry.repositories.delete`, et l'ancien repo
# peut être nettoyé manuellement plus tard.
removed {
  from = google_artifact_registry_repository.nest_repo
  lifecycle {
    destroy = false
  }
}

locals {
  # Connexion à Cloud SQL : IP privée directe via VPC egress (prod) sinon socket Unix
  # via le volume Cloud SQL (dev). On n'active jamais les deux chemins simultanément.
  # La bascule DOIT être connue au plan : si `cloudsql_private_ip` est `(known after apply)`
  # (instance modifiée dans le même run), la dériver de la chaîne rendrait les `dynamic`
  # blocks et le ternaire d'env inconnus -> "inconsistent final plan". On préfère donc le
  # booléen explicite `use_private_db` quand il est fourni.
  use_private_db = var.use_private_db != null ? var.use_private_db : (var.cloudsql_private_ip != "")
  use_vpc        = var.vpc_network_name != "" && var.vpc_subnetwork_name != ""

  # Mapping des valeurs "knative" (v1) vers les enums de la v2.
  ingress_v2 = lookup({
    "all"                               = "INGRESS_TRAFFIC_ALL"
    "internal"                          = "INGRESS_TRAFFIC_INTERNAL_ONLY"
    "internal-and-cloud-load-balancing" = "INGRESS_TRAFFIC_INTERNAL_LOAD_BALANCER"
  }, var.ingress_mode, "INGRESS_TRAFFIC_ALL")

  # "private-ranges-only" -> "PRIVATE_RANGES_ONLY", "all-traffic" -> "ALL_TRAFFIC"
  vpc_egress_v2 = upper(replace(var.vpc_egress_setting, "-", "_"))
}

resource "google_cloud_run_v2_service" "backend" {
  name     = var.service_name
  location = var.region
  ingress  = local.ingress_v2

  # v2 protège la suppression par défaut. dev : false ; prod via la variable.
  deletion_protection = var.deletion_protection

  template {
    service_account = var.runtime_service_account_email

    scaling {
      min_instance_count = var.min_instances
      max_instance_count = var.max_instances
    }

    # Egress VPC direct (prod) : IP privée Cloud SQL / Redis.
    dynamic "vpc_access" {
      for_each = local.use_vpc ? [1] : []
      content {
        egress = local.vpc_egress_v2
        network_interfaces {
          network    = var.vpc_network_name
          subnetwork = var.vpc_subnetwork_name
        }
      }
    }

    # Socket Cloud SQL monté (dev) quand pas d'IP privée directe.
    dynamic "volumes" {
      for_each = local.use_private_db ? [] : [1]
      content {
        name = "cloudsql"
        cloud_sql_instance {
          instances = [var.cloudsql_instance_connection_name]
        }
      }
    }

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

      dynamic "volume_mounts" {
        for_each = local.use_private_db ? [] : [1]
        content {
          name       = "cloudsql"
          mount_path = "/cloudsql"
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
        value_source {
          secret_key_ref {
            secret  = var.db_password_secret_name
            version = "latest"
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
        value_source {
          secret_key_ref {
            secret  = var.redis_password_secret_name
            version = "latest"
          }
        }
      }
      env {
        name  = "REDIS_TLS_ENABLED"
        value = tostring(var.redis_tls_enabled)
      }
      env {
        name  = "ADMIN_JS_SKIP_BUNDLE"
        value = "true"
      }
      env {
        name = "AUTH_JWT_SECRET"
        value_source {
          secret_key_ref {
            secret  = var.auth_jwt_secret_name
            version = "latest"
          }
        }
      }
      env {
        name  = "AUTH_JWT_TOKEN_EXPIRES_IN"
        value = var.auth_jwt_token_expires_in
      }
      env {
        name = "AUTH_REFRESH_SECRET"
        value_source {
          secret_key_ref {
            secret  = var.auth_refresh_secret_name
            version = "latest"
          }
        }
      }
      env {
        name  = "AUTH_REFRESH_TOKEN_EXPIRES_IN"
        value = var.auth_refresh_token_expires_in
      }
      env {
        name = "AUTH_FORGOT_SECRET"
        value_source {
          secret_key_ref {
            secret  = var.auth_forgot_secret_name
            version = "latest"
          }
        }
      }
      env {
        name  = "AUTH_FORGOT_TOKEN_EXPIRES_IN"
        value = var.auth_forgot_token_expires_in
      }
      env {
        name = "AUTH_CONFIRM_EMAIL_SECRET"
        value_source {
          secret_key_ref {
            secret  = var.auth_confirm_email_secret_name
            version = "latest"
          }
        }
      }
      env {
        name  = "AUTH_CONFIRM_EMAIL_TOKEN_EXPIRES_IN"
        value = var.auth_confirm_email_token_expires_in
      }
      env {
        name = "ADMIN_SESSION_SECRET"
        value_source {
          secret_key_ref {
            secret  = var.admin_session_secret_name
            version = "latest"
          }
        }
      }
      env {
        name = "ADMIN_COOKIE_PASSWORD"
        value_source {
          secret_key_ref {
            secret  = var.admin_cookie_password_name
            version = "latest"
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
        value_source {
          secret_key_ref {
            secret  = var.mail_password_secret_name
            version = "latest"
          }
        }
      }
      env {
        name  = "MAIL_IGNORE_TLS"
        value = tostring(var.mail_ignore_tls)
      }
      env {
        name  = "MAIL_SECURE"
        value = tostring(var.mail_secure)
      }
      env {
        name  = "MAIL_REQUIRE_TLS"
        value = tostring(var.mail_require_tls)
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
        value = tostring(var.app_debug)
      }
    }
  }

  traffic {
    type    = "TRAFFIC_TARGET_ALLOCATION_TYPE_LATEST"
    percent = 100
  }

  # CI MAÎTRE DU RUNTIME : l'infra crée le service (et pose une config initiale
  # cohérente au 1er apply), mais la CI backend possède ensuite le déploiement —
  # image, variables d'env (dont secrets), egress VPC et routage (canary/tags).
  # On ignore donc ces champs pour ne pas écraser ses déploiements à chaque apply.
  # La v2 gère les noms de révision automatiquement -> plus de 409.
  lifecycle {
    ignore_changes = [
      template[0].containers[0].image,
      template[0].containers[0].env,
      template[0].vpc_access,
      traffic,
      template[0].annotations,
      template[0].labels,
      # Posés par `gcloud run deploy` (CI) -> on les ignore pour des plans propres.
      client,
      client_version,
      scaling,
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
resource "google_cloud_run_v2_service_iam_member" "public_invoker" {
  count    = var.allow_unauthenticated ? 1 : 0
  project  = var.project_id
  location = var.region
  name     = google_cloud_run_v2_service.backend.name
  role     = "roles/run.invoker"
  member   = "allUsers"
}

resource "google_cloud_run_v2_service_iam_member" "authorized_invoker" {
  for_each = toset(var.invoker_members)
  project  = var.project_id
  location = var.region
  name     = google_cloud_run_v2_service.backend.name
  role     = "roles/run.invoker"
  member   = each.value
}

output "cloud_run_url" {
  value       = google_cloud_run_v2_service.backend.uri
  description = "Public URL of the backend Cloud Run service"
}

output "service_name" {
  value       = google_cloud_run_v2_service.backend.name
  description = "Name of the backend Cloud Run service"
}
