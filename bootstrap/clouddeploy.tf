# =============================================================================
# Google Cloud Deploy — service accounts d'exécution + droits CI/opérateur
#
# Prérequis (Phase 0) à la migration du déploiement backend vers Cloud Deploy
# (déploiement dev automatique, promotion prod manuelle avec approbation) :
#   - 1 SA d'exécution Cloud Deploy par env (rendu + déploiement + hooks)
#   - droit pour la CI dev de créer des releases (roles/clouddeploy.releaser)
#   - droits d'approbation/promotion pour l'opérateur humain
#
# Les bindings actAs exec -> runtime / migration vivent dans les states env
# (environments/{dev,prod}/clouddeploy.tf), là où ces SA sont définis.
# =============================================================================

variable "clouddeploy_exec_sa_roles" {
  description = "Rôles projet des SA d'exécution Cloud Deploy (dev & prod)."
  type        = list(string)
  default = [
    "roles/clouddeploy.jobRunner",
    "roles/run.developer",
    "roles/logging.logWriter",
    "roles/artifactregistry.reader",
    "roles/storage.objectAdmin", # bucket de staging <region>.deploy-artifacts.<project>.appspot.com (auto-créé)
    # Le hook predeploy migrate-db résout le digest via `gcloud deploy releases describe`
    # -> l'exec SA a besoin de clouddeploy.releases.get (lecture seule du pipeline/releases).
    "roles/clouddeploy.viewer",
  ]
}

variable "clouddeploy_operators" {
  description = "Principals IAM autorisés à promouvoir/approuver les rollouts Cloud Deploy (ex. user:alice@example.com)."
  type        = list(string)
  default     = ["user:raphael@insset.fr"]
}

# --- SA d'exécution (un par env, isolation dev/prod) ---
resource "google_service_account" "clouddeploy_exec_dev" {
  account_id   = "clouddeploy-exec-dev"
  display_name = "Cloud Deploy execution (dev)"
}

resource "google_service_account" "clouddeploy_exec_prod" {
  account_id   = "clouddeploy-exec-prod"
  display_name = "Cloud Deploy execution (prod)"
}

resource "google_project_iam_member" "clouddeploy_exec_dev_roles" {
  for_each = toset(var.clouddeploy_exec_sa_roles)
  project  = var.project_id
  role     = each.value
  member   = "serviceAccount:${google_service_account.clouddeploy_exec_dev.email}"
}

resource "google_project_iam_member" "clouddeploy_exec_prod_roles" {
  for_each = toset(var.clouddeploy_exec_sa_roles)
  project  = var.project_id
  role     = each.value
  member   = "serviceAccount:${google_service_account.clouddeploy_exec_prod.email}"
}

# --- CI : le déployeur dev crée les releases Cloud Deploy ---
# (la promotion prod est manuelle/opérateur ; le déployeur prod n'en a pas besoin)
resource "google_project_iam_member" "deployer_dev_releaser" {
  project = var.project_id
  role    = "roles/clouddeploy.releaser"
  member  = "serviceAccount:${var.deployer_sa_email}"
}

# À la création d'une release, Cloud Deploy REND le manifeste de CHAQUE target
# (dev ET prod) sous le SA d'exécution de la target -> actAs requis sur les deux.
resource "google_service_account_iam_member" "deployer_dev_act_as_exec" {
  for_each = {
    dev  = google_service_account.clouddeploy_exec_dev.name
    prod = google_service_account.clouddeploy_exec_prod.name
  }
  service_account_id = each.value
  role               = "roles/iam.serviceAccountUser"
  member             = "serviceAccount:${var.deployer_sa_email}"
}

# --- Opérateur humain : promotion + approbation prod ---
resource "google_project_iam_member" "clouddeploy_operator" {
  for_each = toset(var.clouddeploy_operators)
  project  = var.project_id
  role     = "roles/clouddeploy.operator"
  member   = each.value
}

resource "google_project_iam_member" "clouddeploy_approver" {
  for_each = toset(var.clouddeploy_operators)
  project  = var.project_id
  role     = "roles/clouddeploy.approver"
  member   = each.value
}

# L'opérateur déclenche les rollouts/promotions qui "utilisent" les SA d'exécution.
resource "google_service_account_iam_member" "operator_act_as_exec_dev" {
  for_each           = toset(var.clouddeploy_operators)
  service_account_id = google_service_account.clouddeploy_exec_dev.name
  role               = "roles/iam.serviceAccountUser"
  member             = each.value
}

resource "google_service_account_iam_member" "operator_act_as_exec_prod" {
  for_each           = toset(var.clouddeploy_operators)
  service_account_id = google_service_account.clouddeploy_exec_prod.name
  role               = "roles/iam.serviceAccountUser"
  member             = each.value
}

# --- CI : accès au bucket de staging source de `releases create --source=.` ---
# Avec `--source`, gcloud uploade le tarball du repo (skaffold.yaml + deploy/*.yaml)
# dans le bucket de staging par défaut de Cloud Deploy `<hash>_clouddeploy`
# (auto-créé par gcloud, hors Terraform). Le deployer SA n'y avait aucun droit
# (storage.buckets.get refusé -> échec de la 1re release créée par la CI).
# On accorde donc le rôle SCOPÉ AU BUCKET (buckets.get + objects.* sur ce seul
# bucket, pas de droit storage projet). Le nom est stable par projet+région.
resource "google_storage_bucket_iam_member" "deployer_source_staging" {
  bucket = "a2ebe1db2a794a0cb324734c570b0fb5_clouddeploy"
  role   = "roles/storage.admin"
  member = "serviceAccount:${var.deployer_sa_email}"
}

# =============================================================================
# Outputs — emails à reporter dans les tfvars des environnements
# (variable clouddeploy_exec_sa_email de chaque env)
# =============================================================================
output "clouddeploy_exec_dev_sa_email" {
  value       = google_service_account.clouddeploy_exec_dev.email
  description = "SA d'exécution Cloud Deploy (dev)."
}

output "clouddeploy_exec_prod_sa_email" {
  value       = google_service_account.clouddeploy_exec_prod.email
  description = "SA d'exécution Cloud Deploy (prod)."
}
