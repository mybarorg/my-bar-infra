variable "project_id" {
  description = "GCP project id hosting the Terraform state bucket."
  type        = string
}

variable "region" {
  description = "GCP region for the Terraform state bucket."
  type        = string
}

variable "terraform_sa_email" {
  description = "Email du service account GitHub Actions utilisé pour les applies Terraform."
  type        = string
}
