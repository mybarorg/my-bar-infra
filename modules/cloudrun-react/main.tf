resource "google_cloud_run_v2_service" "frontend" {
  name     = var.service_name
  location = var.region

  # v2 bloque la suppression par défaut. dev : false (recreate toléré) ;
  # prod pourra passer true via la variable.
  deletion_protection = var.deletion_protection

  template {
    # Runtime SA dédié (§1.4) : l'infra possède l'identité d'exécution du service ;
    # la CI frontend possède le reste du déploiement (image, scaling, trafic…).
    service_account = var.runtime_service_account_email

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

  # Partage de responsabilités : l'infra possède l'existence du service, l'IAM, le
  # LB et désormais le `template.service_account` (§1.4). La CI frontend possède
  # le déploiement applicatif (image, scaling, annotations, trafic, canary) -> on
  # ignore ces champs-là, mais PLUS `service_account` (sinon la CI le réécrirait).
  lifecycle {
    ignore_changes = [
      template[0].containers,
      template[0].scaling,
      template[0].annotations,
      template[0].labels,
      template[0].revision,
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
