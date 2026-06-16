# =============================================================================
# Digger (OpenTaco) — bucket GCS dédié aux locks PR-level + artefacts de plan.
#
# Pourquoi un bucket DÉDIÉ (et non le bucket de state) : Digger pose ses locks et
# écrit le tfplan avec roles/storage.objectAdmin. L'accorder sur le bucket de
# state donnerait au SA de plan read-only (ci-tf-plan) un droit d'écriture sur le
# state lui-même -> régression. Un bucket séparé rend ce droit inoffensif.
#
# Accès :
#   - ci-terraform-dev (SA d'apply Digger) a déjà roles/storage.admin au niveau
#     projet (var.terraform_env_sa_roles) -> couvert, pas de binding explicite.
#   - ci-tf-plan (read-only) n'a que objectViewer sur le state -> doit être
#     autorisé ici : il acquiert le lock ET écrit le tfplan lors du PLAN (PR).
# =============================================================================

resource "google_storage_bucket" "digger" {
  name          = "${var.project_id}-digger"
  location      = var.region
  force_destroy = true # locks + artefacts de plan = données éphémères

  uniform_bucket_level_access = true
  public_access_prevention    = "enforced"

  # Un tfplan peut contenir des valeurs sensibles -> même CMEK que le state.
  encryption {
    default_kms_key_name = module.cloudstorage_terraform_state.tfstate_kms_key
  }

  # Purge des locks périmés et des artefacts de plan déjà appliqués.
  lifecycle_rule {
    condition {
      age = 7
    }
    action {
      type = "Delete"
    }
  }

  labels = {
    environment = "shared"
    managed_by  = "terraform"
  }
}

# SA de plan read-only : doit pouvoir poser/lever le lock et écrire le tfplan.
resource "google_storage_bucket_iam_member" "ci_tf_plan_digger" {
  bucket = google_storage_bucket.digger.name
  role   = "roles/storage.objectAdmin"
  member = "serviceAccount:${google_service_account.ci_tf_plan.email}"
}

output "digger_bucket_name" {
  value       = google_storage_bucket.digger.name
  description = "Bucket GCS des locks PR-level et artefacts de plan Digger."
}
