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
  source             = "../modules/cloudstorage-infra"
  project_id         = var.project_id
  region             = var.region
  terraform_sa_email = var.terraform_sa_email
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
