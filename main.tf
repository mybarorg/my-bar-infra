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

module "database" {
  source        = "./modules/cloudsql-pg"
  project_id    = var.project_id
  region        = var.region
  instance_name = "my-bar-db-instance-dev"
  db_name       = var.db_name
  db_user       = var.db_user
  db_password   = var.db_password
}

module "cloudrun_backend" {
  source                            = "./modules/cloudrun-nest"
  project_id                        = var.project_id
  region                            = var.region
  image_name                        = var.backend_image_name
  cloudsql_instance_connection_name = module.database.instance_connection_name
  db_name                           = module.database.db_name
  db_user                           = module.database.db_user
  db_password                       = var.db_password
  redis_host                        = var.redis_host
  redis_port                        = var.redis_port
  redis_password                    = var.redis_password
}