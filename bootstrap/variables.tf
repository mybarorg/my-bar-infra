variable "project_id" {
  description = "GCP project id hosting the Terraform state bucket."
  type        = string
}

variable "region" {
  description = "GCP region for the Terraform state bucket."
  type        = string
}
