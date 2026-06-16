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
  default     = "prod"
}

variable "github_environment_bootstrap" {
  description = "Nom de l'environnement GitHub utilisé pour les applies bootstrap (claim assertion.environment)."
  type        = string
  default     = "bootstrap"
}


variable "terraform_env_sa_roles" {
  description = "Rôles projet des SA Terraform dev et prod (alignés, sans roles/editor)."
  type        = list(string)
  default = [
    "roles/run.admin",
    # Déployer un service Cloud Run vérifie que l'IDENTITÉ APPELANTE (le SA Terraform)
    # peut lire l'image -> sans ce reader, l'update échoue en
    # "artifactregistry.repositories.downloadArtifacts denied". Le robot Cloud Run a son
    # propre reader (cf. main.tf), mais il ne couvre pas l'appelant.
    "roles/artifactregistry.reader",
    "roles/cloudsql.admin",
    "roles/redis.admin",
    "roles/secretmanager.admin",
    "roles/storage.admin",
    "roles/compute.admin",
    "roles/compute.securityAdmin",
    "roles/monitoring.admin",
    "roles/logging.configWriter",
    "roles/serviceusage.serviceUsageAdmin",
    "roles/servicenetworking.networksAdmin",
    "roles/iam.serviceAccountAdmin",
    "roles/resourcemanager.projectIamAdmin",
  ]
}

# Rôles granulaires du SA Terraform bootstrap (WIF pool, IAM projet, state, KMS,
# Artifact Registry). Périmètre le plus privilégié -> isolé sur son propre SA.
variable "terraform_bootstrap_sa_roles" {
  description = "Rôles projet du SA Terraform bootstrap (sans roles/editor)."
  type        = list(string)
  default = [
    "roles/iam.workloadIdentityPoolAdmin",
    "roles/iam.serviceAccountAdmin",
    "roles/resourcemanager.projectIamAdmin",
    "roles/serviceusage.serviceUsageAdmin",
    "roles/artifactregistry.admin",
    "roles/cloudkms.admin",
    "roles/storage.admin",
    "roles/clouddeploy.admin",        # gérer le delivery pipeline + targets Cloud Deploy
    "roles/pubsub.admin",             # topic clouddeploy-resources + push subscription + IAM topic
    "roles/cloudfunctions.admin",     # Cloud Function v2 (le pont)
    "roles/run.admin",                # service Cloud Run sous-jacent (gen2) + run.invoker
    "roles/secretmanager.admin",      # conteneur du secret de la clé GitHub App + IAM
    "roles/cloudbuild.builds.editor", # build de la source de la fonction (Cloud Build)
  ]
}

variable "deployer_prod_sa_roles" {
  description = "Rôles projet du SA déployeur prod. Le serviceAccountUser projet est remplacé par des actAs scopés sur les SAs de runtime (cf. environments/prod/main.tf)."
  type        = list(string)
  default = [
    "roles/run.admin",
    "roles/artifactregistry.writer",
  ]
}
