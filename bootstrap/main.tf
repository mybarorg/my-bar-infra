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

output "tfstate_bucket_name" {
  value       = module.cloudstorage_terraform_state.tfstate_bucket_name
  description = "Terraform state bucket name."
}
