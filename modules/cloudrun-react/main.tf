resource "google_cloud_run_v2_service" "frontend" {
  name     = var.service_name
  location = var.region

  # v2 bloque la suppression par défaut. dev : false (recreate toléré) ;
  # prod pourra passer true via la variable.
  deletion_protection = var.deletion_protection

  template {
    scaling {
      min_instance_count = var.min_instances
      max_instance_count = var.max_instances
    }
    containers {
      image = var.image_name
      ports {
        container_port = 80
      }
      resources {
        limits = {
          cpu    = var.cpu_limit
          memory = var.memory_limit
        }
      }
    }
  }

  # Le service frontend est déployé par la CI du repo frontend (image, env,
  # révisions, canary, trafic). L'infra ne possède que l'existence du service +
  # l'IAM + le LB. On ignore donc tout le `template` et le `traffic` : le bloc
  # ci-dessus ne sert qu'à la 1re création (placeholder).
  #
  # En v2, les noms de révision sont gérés automatiquement par Cloud Run -> plus
  # de 409 "revision already exists", contrairement à la v1.
  lifecycle {
    ignore_changes = [
      template,
      traffic,
      # Posés par `gcloud run deploy` (CI) -> on les ignore pour des plans propres.
      client,
      client_version,
      scaling,
    ]
  }
}

# Accès public (allUsers invoker)
resource "google_cloud_run_v2_service_iam_member" "public_invoker" {
  count    = var.allow_unauthenticated ? 1 : 0
  project  = var.project_id
  location = var.region
  name     = google_cloud_run_v2_service.frontend.name
  role     = "roles/run.invoker"
  member   = "allUsers"
}

output "cloud_run_url" {
  value       = google_cloud_run_v2_service.frontend.uri
  description = "URL publique du service Cloud Run"
}
