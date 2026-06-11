variable "project_id" {
  description = "GCP project id hosting the Terraform state bucket."
  type        = string
}

variable "region" {
  description = "GCP region for the Terraform state bucket."
  type        = string
}

variable "terraform_sa_email" {
  description = "Email du service account GitHub Actions utilisé pour les applies Terraform (dev)."
  type        = string
}

variable "deployer_sa_email" {
  description = "Email du SA déployeur Cloud Run existant (dev), impersonné par les repos frontend/backend."
  type        = string
}

# --- Workload Identity Federation / OIDC GitHub ---

variable "github_owner" {
  description = "Owner GitHub (org) autorisé par le provider WIF."
  type        = string
  default     = "mybarorg"
}

variable "infra_repo" {
  description = "Nom du repo d'infrastructure Terraform."
  type        = string
  default     = "my-bar-infra"
}

variable "frontend_repo" {
  description = "Nom du repo frontend."
  type        = string
  default     = "my-bar-frontend"
}

variable "backend_repo" {
  description = "Nom du repo backend."
  type        = string
  default     = "my-bar-backend"
}

variable "github_environment_prod" {
  description = "Nom de l'environnement GitHub utilisé pour les déploiements/applies prod (claim assertion.environment)."
  type        = string
  default     = "production"
}

variable "terraform_prod_sa_roles" {
  description = "Rôles projet du SA Terraform prod. À aligner sur ceux du SA dev existant."
  type        = list(string)
  default = [
    "roles/editor",
    "roles/compute.admin",
    "roles/compute.securityAdmin",
    "roles/resourcemanager.projectIamAdmin",
    "roles/secretmanager.admin",
    "roles/iam.serviceAccountAdmin",
  ]
}

variable "deployer_prod_sa_roles" {
  description = "Rôles projet du SA déployeur prod. À aligner sur ceux du déployeur dev existant."
  type        = list(string)
  default = [
    "roles/run.admin",
    "roles/iam.serviceAccountUser",
    "roles/artifactregistry.writer",
  ]
}
