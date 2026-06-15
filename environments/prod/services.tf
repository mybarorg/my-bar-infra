locals {
  required_project_services = toset([
    "run.googleapis.com",
    "artifactregistry.googleapis.com",
    "sqladmin.googleapis.com",
    "secretmanager.googleapis.com",
    "compute.googleapis.com",
    "monitoring.googleapis.com",
    "logging.googleapis.com",
    "redis.googleapis.com",
    "servicenetworking.googleapis.com",
    "clouddeploy.googleapis.com",
    "cloudbuild.googleapis.com",
  ])
}

resource "google_project_service" "required" {
  for_each = local.required_project_services

  project = var.project_id
  service = each.value

  disable_on_destroy = false
}
