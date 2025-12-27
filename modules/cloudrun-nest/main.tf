resource "google_artifact_registry_repository" "nest_repo" {
  location      = var.region
  repository_id = "my-bar-backend-dev"
  description   = "Repository for the NestJS backend"
  format        = "DOCKER"
}

resource "google_cloud_run_service" "backend" {
  name     = "my-bar-backend-dev"
  location = var.region

  template {
    metadata {
      annotations = {
        "run.googleapis.com/cloudsql-instances" = var.cloudsql_instance_connection_name
      }
    }
    spec {
      containers {
        image = var.image_name
        ports {
          container_port = 3000
        }
        env {
          name  = "DATABASE_HOST" # Usually socket path for Cloud SQL
          value = "/cloudsql/${var.cloudsql_instance_connection_name}"
        }
        env {
            name = "DATABASE_PORT"
            value = "5432"
        }
        env {
          name  = "DATABASE_USERNAME"
          value = var.db_user
        }
        env {
          name  = "DATABASE_PASSWORD"
          value = var.db_password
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
          name = "REDIS_HOST"
          value = var.redis_host
        }
        env {
          name = "REDIS_PORT"
          value = var.redis_port
        }
        env {
          name = "REDIS_PASSWORD"
          value = var.redis_password
        }
        env {
          name = "REDIS_TLS_ENABLED"
          value = "true"
        }
        env {
          name = "ADMIN_JS_SKIP_BUNDLE"
          value = "true"
        }
        # Add other necessary env vars here, e.g. NODE_ENV
        env {
          name  = "NODE_ENV"
          value = "production"
        }
      }
    }
  }

  traffic {
    percent         = 100
    latest_revision = true
  }
}

# Allow public access
resource "google_cloud_run_service_iam_member" "public_invoker" {
  service  = google_cloud_run_service.backend.name
  location = var.region
  role     = "roles/run.invoker"
  member   = "allUsers"
}

output "cloud_run_url" {
  value = google_cloud_run_service.backend.status[0].url
  description = "Public URL of the backend Cloud Run service"
}
