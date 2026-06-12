# =============================================================================
# Workload Identity Federation (OIDC GitHub Actions -> GCP, sans clé statique)
#
# Un seul pool/provider partagé pour tous les repos de l'org GitHub :
#   - mybarorg/my-bar-infra    (Terraform)
#   - mybarorg/my-bar-frontend (déploiement Cloud Run)
#   - mybarorg/my-bar-backend  (déploiement Cloud Run)
#
# Scoping de l'impersonation :
#   - dev  : principalSet par repo  -> tout run du repo
#   - prod : principal par sujet    -> uniquement les runs ciblant
#            l'environnement GitHub "production" (claim assertion.sub)
# =============================================================================

# --- APIs requises ---
resource "google_project_service" "sts" {
  project            = var.project_id
  service            = "sts.googleapis.com"
  disable_on_destroy = false
}

resource "google_project_service" "iamcredentials" {
  project            = var.project_id
  service            = "iamcredentials.googleapis.com"
  disable_on_destroy = false
}

# Le SA Terraform (dev) exécute le bootstrap et crée le pool -> rôle d'admin WIF
resource "google_project_iam_member" "terraform_wif_pool_admin" {
  project = var.project_id
  role    = "roles/iam.workloadIdentityPoolAdmin"
  member  = local.terraform_sa
}

# --- Pool + provider OIDC ---
resource "google_iam_workload_identity_pool" "github" {
  workload_identity_pool_id = "github-actions"
  display_name              = "GitHub Actions"
  description               = "OIDC federation pour les repos ${var.github_owner}"

  depends_on = [
    google_project_service.sts,
    google_project_service.iamcredentials,
    google_project_iam_member.terraform_wif_pool_admin,
  ]
}

resource "google_iam_workload_identity_pool_provider" "github" {
  workload_identity_pool_id          = google_iam_workload_identity_pool.github.workload_identity_pool_id
  workload_identity_pool_provider_id = "github"
  display_name                       = "GitHub OIDC"

  attribute_mapping = {
    "google.subject"        = "assertion.sub"
    "attribute.repository"  = "assertion.repository"
    "attribute.ref"         = "assertion.ref"
    "attribute.environment" = "assertion.environment"
  }

  # Frontière de sécurité : seuls les repos de l'org sont acceptés par le provider
  attribute_condition = "assertion.repository_owner == '${var.github_owner}'"

  oidc {
    issuer_uri = "https://token.actions.githubusercontent.com"
  }
}

locals {
  wif_pool = google_iam_workload_identity_pool.github.name

  infra_repo_full    = "${var.github_owner}/${var.infra_repo}"
  frontend_repo_full = "${var.github_owner}/${var.frontend_repo}"
  backend_repo_full  = "${var.github_owner}/${var.backend_repo}"

  # principalSet : n'importe quel run du repo (toute branche / tout environnement)
  principal_repo = {
    infra    = "principalSet://iam.googleapis.com/${local.wif_pool}/attribute.repository/${local.infra_repo_full}"
    frontend = "principalSet://iam.googleapis.com/${local.wif_pool}/attribute.repository/${local.frontend_repo_full}"
    backend  = "principalSet://iam.googleapis.com/${local.wif_pool}/attribute.repository/${local.backend_repo_full}"
  }

  # principal : sujet exact d'un run ciblant l'environnement GitHub "production"
  # sub GitHub = repo:OWNER/REPO:environment:ENV
  principal_prod = {
    infra    = "principal://iam.googleapis.com/${local.wif_pool}/subject/repo:${local.infra_repo_full}:environment:${var.github_environment_prod}"
    frontend = "principal://iam.googleapis.com/${local.wif_pool}/subject/repo:${local.frontend_repo_full}:environment:${var.github_environment_prod}"
    backend  = "principal://iam.googleapis.com/${local.wif_pool}/subject/repo:${local.backend_repo_full}:environment:${var.github_environment_prod}"
  }

  # principal : sujet exact d'un run infra ciblant l'environnement GitHub "bootstrap"
  principal_bootstrap = {
    infra = "principal://iam.googleapis.com/${local.wif_pool}/subject/repo:${local.infra_repo_full}:environment:${var.github_environment_bootstrap}"
  }
}

# =============================================================================
# Nouveaux service accounts prod
# NB: les rôles ci-dessous doivent rester alignés sur ceux des SA dev existants
#     (ci-terraform-dev / github-actions-deployer). À vérifier après le 1er apply.
# =============================================================================
resource "google_service_account" "ci_terraform_prod" {
  account_id   = "ci-terraform-prod"
  display_name = "CI Terraform (prod)"
}

resource "google_service_account" "deployer_prod" {
  account_id   = "github-actions-deployer-prod"
  display_name = "GitHub Actions deployer (prod)"
}

resource "google_project_iam_member" "ci_terraform_prod_roles" {
  for_each = toset(var.terraform_env_sa_roles)
  project  = var.project_id
  role     = each.value
  member   = "serviceAccount:${google_service_account.ci_terraform_prod.email}"
}

resource "google_project_iam_member" "deployer_prod_roles" {
  for_each = toset(var.deployer_prod_sa_roles)
  project  = var.project_id
  role     = each.value
  member   = "serviceAccount:${google_service_account.deployer_prod.email}"
}

# =============================================================================
# Bindings WIF : qui peut impersonner quel SA
# =============================================================================

# Terraform DEV : plan (dev+prod), apply bootstrap, apply dev -> tout run du repo infra
resource "google_service_account_iam_member" "wif_terraform_dev" {
  service_account_id = "projects/${var.project_id}/serviceAccounts/${var.terraform_sa_email}"
  role               = "roles/iam.workloadIdentityUser"
  member             = local.principal_repo.infra
}

# Terraform PROD : apply prod -> uniquement les runs infra ciblant l'env GitHub "production"
resource "google_service_account_iam_member" "wif_terraform_prod" {
  service_account_id = google_service_account.ci_terraform_prod.name
  role               = "roles/iam.workloadIdentityUser"
  member             = local.principal_prod.infra
}

# Deployer DEV : déploiements dev depuis frontend + backend
resource "google_service_account_iam_member" "wif_deployer_dev" {
  for_each = {
    frontend = local.principal_repo.frontend
    backend  = local.principal_repo.backend
  }
  service_account_id = "projects/${var.project_id}/serviceAccounts/${var.deployer_sa_email}"
  role               = "roles/iam.workloadIdentityUser"
  member             = each.value
}

# Deployer PROD : déploiements prod depuis frontend + backend (env GitHub "production")
resource "google_service_account_iam_member" "wif_deployer_prod" {
  for_each = {
    frontend = local.principal_prod.frontend
    backend  = local.principal_prod.backend
  }
  service_account_id = google_service_account.deployer_prod.name
  role               = "roles/iam.workloadIdentityUser"
  member             = each.value
}

# =============================================================================
# Outputs
# =============================================================================
output "wif_provider" {
  value       = google_iam_workload_identity_pool_provider.github.name
  description = "Valeur à mettre dans la variable GitHub WIF_PROVIDER (workload_identity_provider)."
}

output "wif_pool" {
  value       = google_iam_workload_identity_pool.github.name
  description = "Nom complet du pool Workload Identity."
}

output "ci_terraform_prod_sa_email" {
  value       = google_service_account.ci_terraform_prod.email
  description = "SA Terraform prod -> variable GitHub WIF_SA_TERRAFORM_PROD."
}

output "deployer_prod_sa_email" {
  value       = google_service_account.deployer_prod.email
  description = "SA déployeur prod -> à utiliser dans les repos frontend/backend (déploiements prod)."
}
