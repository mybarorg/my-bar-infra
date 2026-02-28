terraform {
  required_version = ">= 1.5.0"

  backend "gcs" {
    bucket = "mybar-472412-terraform-state"
    prefix = "my-bar-infra"
  }

  required_providers {
    google = {
      source  = "hashicorp/google"
      version = "~> 6.0"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.0"
    }
  }
}

provider "google" {
  project = var.project_id
  region  = var.region
}

locals {
  is_prod = terraform.workspace == "prod"
}

resource "google_service_account" "backend_runtime" {
  account_id   = var.backend_service_account_id
  display_name = "My Bar Backend Runtime"
}

module "cloudrun_react" {
  source                = "./modules/cloudrun-react"
  project_id            = var.project_id
  region                = var.region
  image_name            = var.image_name
  allow_unauthenticated = var.allow_public_frontend
}

module "database" {
  source                         = "./modules/cloudsql-pg"
  project_id                     = var.project_id
  region                         = var.region
  instance_name                  = "my-bar-db-instance-${terraform.workspace}"
  db_name                        = var.db_name
  db_user                        = var.db_user
  db_password                    = random_password.db_password.result
  deletion_protection            = local.is_prod
  availability_type              = local.is_prod ? "REGIONAL" : "ZONAL"
  backup_enabled                 = true
  point_in_time_recovery_enabled = local.is_prod
}

module "cloudrun_backend" {
  source                              = "./modules/cloudrun-nest"
  project_id                          = var.project_id
  region                              = var.region
  image_name                          = var.backend_image_name
  cloudsql_instance_connection_name   = module.database.instance_connection_name
  db_name                             = module.database.db_name
  db_user                             = module.database.db_user
  db_password_secret_name             = google_secret_manager_secret.db_password.secret_id
  redis_host                          = var.redis_host
  redis_port                          = var.redis_port
  redis_password_secret_name          = google_secret_manager_secret.redis_password.secret_id
  redis_tls_enabled                   = var.redis_tls_enabled
  auth_jwt_secret_name                = google_secret_manager_secret.auth_jwt_secret.secret_id
  auth_jwt_token_expires_in           = var.auth_jwt_token_expires_in
  auth_refresh_secret_name            = google_secret_manager_secret.auth_refresh_secret.secret_id
  auth_refresh_token_expires_in       = var.auth_refresh_token_expires_in
  auth_forgot_secret_name             = google_secret_manager_secret.auth_forgot_secret.secret_id
  auth_forgot_token_expires_in        = var.auth_forgot_token_expires_in
  auth_confirm_email_secret_name      = google_secret_manager_secret.auth_confirm_email_secret.secret_id
  auth_confirm_email_token_expires_in = var.auth_confirm_email_token_expires_in
  admin_session_secret_name           = google_secret_manager_secret.admin_session_secret.secret_id
  admin_cookie_password_name          = google_secret_manager_secret.admin_cookie_password.secret_id
  storage_bucket_name                 = google_storage_bucket.attachments.name
  app_cors_origin                     = var.app_cors_origin
  google_client_id                    = var.google_client_id
  runtime_service_account_email       = google_service_account.backend_runtime.email
  allow_unauthenticated               = var.allow_public_backend
  invoker_members                     = var.backend_invoker_members
  storage_bucket_member_map = {
    backend_runtime = "serviceAccount:${google_service_account.backend_runtime.email}"
  }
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
  count  = var.allow_public_attachments_read ? 1 : 0
  bucket = google_storage_bucket.attachments.name
  role   = "roles/storage.objectViewer"
  member = "allUsers"
}
