# =============================================================================
# CI Terraform — Service account read-only pour `terraform plan` (PR)
#
# Le job `plan` se déclenche à l'ouverture d'une PR, donc sur du code non encore
# relu. `init`/`plan` peuvent exécuter du code arbitraire (data sources externes,
# configuration de provider, modules tiers). Ce SA n'a donc AUCUN droit
# d'écriture :
#   - roles/viewer (projet)         : lecture des ressources pour le refresh
#   - roles/iam.securityReviewer    : lecture des policies IAM (`*.getIamPolicy`)
#     requise pour rafraîchir les ressources `*_iam_member` (viewer ne couvre pas
#     storage/secretmanager/kms/iam.getIamPolicy). Read-only.
#   - roles/storage.objectViewer    : lecture seule du state distant (bucket GCS)
#
# =============================================================================

resource "google_service_account" "ci_tf_plan" {
  account_id   = "ci-tf-plan"
  display_name = "CI Terraform plan (read-only)"
}

# Lecture des ressources du projet pour le refresh du plan
resource "google_project_iam_member" "ci_tf_plan_viewer" {
  project = var.project_id
  role    = "roles/viewer"
  member  = "serviceAccount:${google_service_account.ci_tf_plan.email}"
}

# Lecture des policies IAM pour le refresh des ressources *_iam_member
resource "google_project_iam_member" "ci_tf_plan_security_reviewer" {
  project = var.project_id
  role    = "roles/iam.securityReviewer"
  member  = "serviceAccount:${google_service_account.ci_tf_plan.email}"
}

# Lecture seule du state distant
resource "google_storage_bucket_iam_member" "ci_tf_plan_state_viewer" {
  bucket = module.cloudstorage_terraform_state.tfstate_bucket_name
  role   = "roles/storage.objectViewer"
  member = "serviceAccount:${google_service_account.ci_tf_plan.email}"
}

# WIF : tout run du repo infra peut impersonner ce SA read-only
resource "google_service_account_iam_member" "wif_ci_tf_plan" {
  service_account_id = google_service_account.ci_tf_plan.name
  role               = "roles/iam.workloadIdentityUser"
  member             = local.principal_repo.infra
}

output "ci_tf_plan_sa_email" {
  value       = google_service_account.ci_tf_plan.email
  description = "SA read-only pour `terraform plan` -> variable GitHub WIF_SA_PLAN."
}
