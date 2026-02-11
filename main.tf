terraform {
  required_version = ">= 1.5.0"

  backend "gcs" {
    bucket = "mybar-472412-terraform-state"
  }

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
  instance_name = "my-bar-db-instance-${terraform.workspace}"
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
  redis_tls_enabled                 = var.redis_tls_enabled
  auth_jwt_secret                   = var.auth_jwt_secret
  auth_jwt_token_expires_in         = var.auth_jwt_token_expires_in
  auth_refresh_secret               = var.auth_refresh_secret
  auth_refresh_token_expires_in     = var.auth_refresh_token_expires_in
  auth_forgot_secret                = var.auth_forgot_secret
  auth_forgot_token_expires_in      = var.auth_forgot_token_expires_in
  auth_confirm_email_secret         = var.auth_confirm_email_secret
  auth_confirm_email_token_expires_in = var.auth_confirm_email_token_expires_in
  admin_session_secret              = var.admin_session_secret
  admin_cookie_password             = var.admin_cookie_password
  storage_bucket_name               = google_storage_bucket.attachments.name
  app_cors_origin                   = var.app_cors_origin
  google_client_id                  = var.google_client_id
}

module "cloudstorage_terraform_state" {
  source     = "./modules/cloudstorage-infra"
  project_id = var.project_id
  region     = var.region
}

resource "google_storage_bucket" "attachments" {
  name          = "${var.project_id}-attachments-${terraform.workspace}"
  location      = var.region
  force_destroy = false

  uniform_bucket_level_access = true

  cors {
    origin          = ["*"]
    method          = ["GET", "HEAD", "PUT", "POST", "DELETE"]
    response_header = ["*"]
    max_age_seconds = 3600
  }
}

resource "google_storage_bucket_iam_member" "public_read" {
  bucket = google_storage_bucket.attachments.name
  role   = "roles/storage.objectViewer"
  member = "allUsers"
}