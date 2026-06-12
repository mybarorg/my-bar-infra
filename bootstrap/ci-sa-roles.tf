resource "google_service_account" "ci_terraform_bootstrap" {
  account_id   = "ci-terraform-bootstrap"
  display_name = "CI Terraform (bootstrap)"
}

resource "google_project_iam_member" "ci_terraform_bootstrap_roles" {
  for_each = toset(var.terraform_bootstrap_sa_roles)
  project  = var.project_id
  role     = each.value
  member   = "serviceAccount:${google_service_account.ci_terraform_bootstrap.email}"
}

# WIF : seuls les runs infra ciblant l'environnement GitHub "bootstrap" peuvent
# impersonner ce SA (périmètre le plus privilégié -> sujet OIDC exact).
resource "google_service_account_iam_member" "wif_terraform_bootstrap" {
  service_account_id = google_service_account.ci_terraform_bootstrap.name
  role               = "roles/iam.workloadIdentityUser"
  member             = local.principal_bootstrap.infra
}

# Rôles d'environnement granulaires pour ci-terraform-dev. compute.admin et
# compute.securityAdmin restent gérés par google_project_iam_member.terraform_*
# dans main.tf -> on les soustrait ici pour ne pas dupliquer le binding.
resource "google_project_iam_member" "terraform_dev_env_roles" {
  for_each = toset(setsubtract(
    var.terraform_env_sa_roles,
    ["roles/compute.admin", "roles/compute.securityAdmin"],
  ))
  project = var.project_id
  role    = each.value
  member  = local.terraform_sa
}

output "ci_terraform_bootstrap_sa_email" {
  value       = google_service_account.ci_terraform_bootstrap.email
  description = "SA Terraform bootstrap -> variable GitHub WIF_SA_TERRAFORM_BOOTSTRAP."
}
