resource "google_artifact_registry_repository" "react_repo" {
  location      = var.region
  repository_id = "my-bar-frontend-dev"
  description   = "Repository for the React frontend"
  format        = "DOCKER"
}

resource "google_cloud_run_service" "frontend" {
  name     = "my-bar-frontend-dev"
  location = var.region

  template {
    spec {
      containers {
        image = var.image_name
        ports {
          container_port = 80
        }
        env {
          name = "VITE_APP_NAME"
          value = "My Bar"
        }
        env {
          name = "VITE_BASE_URL"
          value = "/"
        }
        env {
          name = "VITE_USE_HASH_ROUTE"
          value = "false"
        }
        env {
          name = "VITE_DEFAULT_LANGUAGE"
          value = "fr"
        }
        env {
          name = "VITE_FALLBACK_LANGUAGE"
          value = "fr"
        }
        env {
          name = "VITE_GOOGLE_CLIENT_ID"
          value = var.google_client_id
        }
        env {
          name = "VITE_GOOGLE_MAPS_API_KEY"
          value = var.google_maps_api_key
        }
        env {
          name = "VITE_API_URL"
          value = var.api_url
        }
      }
    }
  }

  traffic {
    percent         = 100
    latest_revision = true
  }
}

# Permet l'accès public
resource "google_cloud_run_service_iam_member" "public_invoker" {
  service  = google_cloud_run_service.frontend.name
  location = var.region
  role     = "roles/run.invoker"
  member   = "allUsers"
}

output "cloud_run_url" {
  value       = google_cloud_run_service.frontend.status[0].url
  description = "URL publique du service Cloud Run"
}