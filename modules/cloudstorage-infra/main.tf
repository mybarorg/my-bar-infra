resource "google_storage_bucket" "terraform_state" {
  name          = "${var.project_id}-${terraform.workspace}-terraform-state"
  location      = var.region
  force_destroy = false

  uniform_bucket_level_access = true

  versioning {
    enabled = true
  }

  lifecycle {
    prevent_destroy = true
  }

  labels = {
    environment = terraform.workspace
    managed_by  = "terraform"
  }
}

output "tfstate_bucket_name" {
  value       = google_storage_bucket.terraform_state.name
  description = "Nom du bucket GCS pour le state Terraform"
}
