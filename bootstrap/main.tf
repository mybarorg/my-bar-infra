terraform {
  required_version = ">= 1.5.0"

  required_providers {
    google = {
      source  = "hashicorp/google"
      version = "~> 6.0"
    }
  }
}

provider "google" {
  project = var.project_id
  region  = var.region
}

module "cloudstorage_terraform_state" {
  source     = "../modules/cloudstorage-infra"
  project_id = var.project_id
  region     = var.region
}

locals {
  terraform_sa = "serviceAccount:${var.terraform_sa_email}"
}

resource "google_project_iam_member" "terraform_compute_admin" {
  project = var.project_id
  role    = "roles/compute.admin"
  member  = local.terraform_sa
}

resource "google_project_iam_member" "terraform_security_admin" {
  project = var.project_id
  role    = "roles/compute.securityAdmin"
  member  = local.terraform_sa
}

resource "google_artifact_registry_repository" "mobile_repo" {
  location      = var.region
  repository_id = "my-bar-mobile"
  description   = "Shared Docker repository for mobile deployment images (dev + prod)"
  format        = "DOCKER"
}

resource "google_artifact_registry_repository" "frontend_repo" {
  location      = var.region
  repository_id = "my-bar-frontend"
  description   = "Shared Docker repository for the React frontend (build once, deploy everywhere)"
  format        = "DOCKER"
}

# Dépôt backend prod provisionné en amont (et non dans environments/prod) : casse la
# dépendance circulaire "le service Cloud Run veut l'image :latest à sa création".
# L'image peut ainsi être poussée AVANT l'unique apply prod. Le dépôt dev reste géré
# par le module cloudrun-nest (manage_artifact_registry = true).
resource "google_artifact_registry_repository" "backend_prod_repo" {
  location      = var.region
  repository_id = "my-bar-backend-prod"
  description   = "Docker repository for the NestJS backend (prod) — provisioned ahead of the prod apply"
  format        = "DOCKER"
}

# Le conteneur du secret mail prod (`mail-password-prod`) n'est PAS géré par Terraform :
# il est créé une fois via gcloud (au même titre que sa valeur, jamais dans le state).
# Le SA bootstrap n'a volontairement aucun droit Secret Manager. Prod le référence par
# son secret_id littéral (cf. environments/prod/secrets.tf -> local.mail_password_secret_id).

output "tfstate_bucket_name" {
  value       = module.cloudstorage_terraform_state.tfstate_bucket_name
  description = "Terraform state bucket name."
}

output "mobile_artifact_registry_repository" {
  value       = google_artifact_registry_repository.mobile_repo.name
  description = "Full name of the shared mobile Artifact Registry repository."
}

output "frontend_artifact_registry_repository" {
  value       = google_artifact_registry_repository.frontend_repo.name
  description = "Full name of the shared frontend Artifact Registry repository."
}

output "backend_prod_artifact_registry_repository" {
  value       = google_artifact_registry_repository.backend_prod_repo.name
  description = "Full name of the prod backend Artifact Registry repository (provisioned ahead of the prod apply)."
}
