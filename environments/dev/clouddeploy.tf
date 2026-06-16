# =============================================================================
# Cloud Deploy — Phase 0 (dev)
#
# actAs du SA d'exécution Cloud Deploy (clouddeploy-exec-dev) sur :
#   * le runtime (google_service_account.backend_runtime) : Cloud Deploy déploie
#     le service Cloud Run sous cette identité.
#   * le SA de migration (google_service_account.backend_deploy, déjà géré ici) :
#     le hook predeploy exécute le job de migration sous cette identité.
#
# Le SA d'exécution lui-même et ses rôles projet sont dans bootstrap/clouddeploy.tf.
# =============================================================================

variable "clouddeploy_exec_sa_email" {
  description = "Email du SA d'exécution Cloud Deploy (dev). Sortie du bootstrap."
  type        = string
}

# Cloud Deploy (exec) déploie le service sous l'identité runtime -> actAs.
resource "google_service_account_iam_member" "clouddeploy_exec_act_as_runtime" {
  service_account_id = google_service_account.backend_runtime.name
  role               = "roles/iam.serviceAccountUser"
  member             = "serviceAccount:${var.clouddeploy_exec_sa_email}"
}

# Le hook predeploy exécute le job de migration sous l'identité backend_deploy -> actAs.
resource "google_service_account_iam_member" "clouddeploy_exec_act_as_deploy" {
  service_account_id = google_service_account.backend_deploy.name
  role               = "roles/iam.serviceAccountUser"
  member             = "serviceAccount:${var.clouddeploy_exec_sa_email}"
}

# Pipeline frontend : Cloud Deploy déploie le service front sous l'identité runtime
# frontend (google_service_account.frontend_runtime) -> actAs requis pour l'exec SA.
resource "google_service_account_iam_member" "clouddeploy_exec_act_as_frontend_runtime" {
  service_account_id = google_service_account.frontend_runtime.name
  role               = "roles/iam.serviceAccountUser"
  member             = "serviceAccount:${var.clouddeploy_exec_sa_email}"
}
