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

module "cloudrun_react" {
  source     = "./modules/cloudrun-react"
  project_id = var.project_id
  region     = var.region
  image_name = var.image_name
}