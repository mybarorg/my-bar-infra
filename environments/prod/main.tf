resource "google_service_account" "backend_runtime" {
  account_id   = "my-bar-backend-prod"
  display_name = "My Bar Backend Runtime"
}

# SA runtime dédié au frontend (§1.4) : identité d'exécution propre, sans aucun
# rôle (front statique = aucun accès GCP). Câblé dans le service en Phase 2 ;
# permet de scoper l'actAs au lieu d'un serviceAccountUser niveau projet.
resource "google_service_account" "frontend_runtime" {
  account_id   = "my-bar-frontend-prod"
  display_name = "My Bar Frontend Runtime"
}

# SA de déploiement DB : identité qui joue les migrations (DDL) via le job Cloud Run
# et devient OWNER des tables. Distinct du SA runtime pour appliquer le moindre
# privilège (runtime = DML seul, cf. GRANT joués par ce SA dans le job de migration).
resource "google_service_account" "backend_deploy" {
  account_id   = "my-bar-deploy-prod"
  display_name = "My Bar Backend Deploy (DB migrations)"
}

module "cloudrun_react" {
  source                        = "../../modules/cloudrun-react"
  project_id                    = var.project_id
  region                        = var.region
  service_name                  = "my-bar-frontend-prod"
  image_name                    = var.image_name
  runtime_service_account_email = google_service_account.frontend_runtime.email
  allow_unauthenticated         = var.allow_public_frontend
  min_instances                 = var.frontend_min_instances
  max_instances                 = var.frontend_max_instances
  cpu_limit                     = var.frontend_cpu_limit
  memory_limit                  = var.frontend_memory_limit

  depends_on = [
    google_project_service.required,
    # actAs requis pour déployer le service avec le SA runtime frontend (cf. backend).
    google_service_account_iam_member.apply_act_as_frontend_runtime,
    google_service_account_iam_member.deployer_act_as_frontend_runtime,
  ]
}

module "database" {
  source                           = "../../modules/cloudsql-pg"
  project_id                       = var.project_id
  region                           = var.region
  instance_name                    = "my-bar-db-instance-prod"
  tier                             = var.db_tier
  db_name                          = var.db_name
  db_user                          = var.db_user
  db_password                      = random_password.db_password.result
  deletion_protection              = true
  availability_type                = "ZONAL"
  backup_enabled                   = true
  point_in_time_recovery_enabled   = true
  ipv4_enabled                     = false
  private_network                  = google_compute_network.prod_private.id
  ssl_mode                         = "ENCRYPTED_ONLY"
  iam_database_authentication      = true
  iam_service_account_email        = google_service_account.backend_runtime.email
  deploy_iam_service_account_email = google_service_account.backend_deploy.email

  depends_on = [
    google_project_service.required,
    google_service_networking_connection.private_services,
  ]
}

module "cloudrun_backend" {
  source                            = "../../modules/cloudrun-nest"
  project_id                        = var.project_id
  region                            = var.region
  service_name                      = "my-bar-backend-prod"
  manage_artifact_registry          = false
  image_name                        = var.backend_image_name
  cloudsql_instance_connection_name = module.database.instance_connection_name
  cloudsql_private_ip               = module.database.private_ip_address
  # Bascule connue au plan : private_ip_address est `(known after apply)` quand l'instance
  # est modifiée dans le même run -> évite "inconsistent final plan" sur les volumes/env.
  use_private_db                      = true
  db_ssl_enabled                      = true
  db_reject_unauthorized              = false
  db_name                             = module.database.db_name
  db_user                             = module.database.db_user
  db_password_secret_name             = google_secret_manager_secret.db_password.secret_id
  redis_host                          = google_redis_instance.backend_cache.host
  redis_port                          = tostring(google_redis_instance.backend_cache.port)
  redis_password_secret_name          = google_secret_manager_secret.redis_password.secret_id
  redis_tls_enabled                   = true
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
  vpc_network_name                    = google_compute_network.prod_private.name
  vpc_subnetwork_name                 = google_compute_subnetwork.prod_private.name
  vpc_egress_setting                  = "private-ranges-only"
  min_instances                       = var.backend_min_instances
  max_instances                       = var.backend_max_instances
  cpu_limit                           = var.backend_cpu_limit
  memory_limit                        = var.backend_memory_limit
  allow_unauthenticated               = var.allow_public_backend
  invoker_members                     = var.backend_invoker_members
  ingress_mode                        = "internal-and-cloud-load-balancing"
  storage_bucket_member_map = {
    backend_runtime = "serviceAccount:${google_service_account.backend_runtime.email}"
  }
  mail_host                 = var.mail_host
  mail_port                 = var.mail_port
  mail_user                 = var.mail_user
  mail_password_secret_name = local.mail_password_secret_id
  mail_ignore_tls           = var.mail_ignore_tls
  mail_secure               = var.mail_secure
  mail_require_tls          = var.mail_require_tls
  mail_default_email        = var.mail_default_email
  mail_default_name         = var.mail_default_name
  mail_client_port          = var.mail_client_port
  qr_code_method            = var.qr_code_method
  app_url                   = var.app_url
  app_debug                 = var.app_debug
  sentry_dsn                = var.sentry_dsn
  sentry_environment        = var.sentry_environment

  depends_on = [
    google_project_service.required,
    google_secret_manager_secret_version.db_password,
    google_secret_manager_secret_version.redis_password,
    google_secret_manager_secret_version.auth_jwt_secret,
    google_secret_manager_secret_version.auth_refresh_secret,
    google_secret_manager_secret_version.auth_forgot_secret,
    google_secret_manager_secret_version.auth_confirm_email_secret,
    google_secret_manager_secret_version.admin_session_secret,
    google_secret_manager_secret_version.admin_cookie_password,
    # actAs requis pour déployer le service avec le SA runtime backend : doit
    # précéder la création du service (sinon course IAM au 1er apply).
    google_service_account_iam_member.apply_act_as_backend_runtime,
    google_service_account_iam_member.deployer_act_as_backend_runtime,
  ]
}

module "lb_frontend" {
  source                 = "../../modules/lb-frontend"
  project_id             = var.project_id
  region                 = var.region
  env                    = "prod"
  cloud_run_service_name = "my-bar-frontend-prod"
  frontend_domain        = var.frontend_domain
  waf_preview            = var.waf_preview
  enable_cdn             = var.enable_cdn
  log_sample_rate        = 0.1

  depends_on = [google_project_service.required]
}

module "lb_iap" {
  source                 = "../../modules/lb-iap"
  project_id             = var.project_id
  region                 = var.region
  env                    = "prod"
  cloud_run_service_name = module.cloudrun_backend.service_name
  api_domain             = var.api_domain
  vpn_cidr_ranges        = var.vpn_cidr_ranges
  waf_preview            = var.waf_preview
  log_sample_rate        = 0.1

  depends_on = [google_project_service.required]
}

resource "google_storage_bucket" "attachments" {
  name          = "${var.project_id}-attachments-prod"
  location      = var.region
  force_destroy = false

  uniform_bucket_level_access = true

  cors {
    origin          = ["https://${var.frontend_domain}"]
    method          = ["GET", "HEAD", "PUT", "POST", "DELETE"]
    response_header = ["*"]
    max_age_seconds = 3600
  }

  depends_on = [google_project_service.required]
}

# Connexion à Cloud SQL via le connecteur (ipType PRIVATE) + auth IAM :
# - cloudsql.client       : ouvrir la connexion (instances.connect + get)
# - cloudsql.instanceUser : se loguer en tant qu'utilisateur IAM de la base
resource "google_project_iam_member" "backend_cloudsql_client" {
  project = var.project_id
  role    = "roles/cloudsql.client"
  member  = "serviceAccount:${google_service_account.backend_runtime.email}"
}

resource "google_project_iam_member" "backend_cloudsql_instance_user" {
  project = var.project_id
  role    = "roles/cloudsql.instanceUser"
  member  = "serviceAccount:${google_service_account.backend_runtime.email}"
}

# Mêmes droits de connexion IAM pour le SA de déploiement (le job de migration s'y
# connecte via le connecteur Cloud SQL en auth IAM pour jouer le DDL).
resource "google_project_iam_member" "deploy_cloudsql_client" {
  project = var.project_id
  role    = "roles/cloudsql.client"
  member  = "serviceAccount:${google_service_account.backend_deploy.email}"
}

resource "google_project_iam_member" "deploy_cloudsql_instance_user" {
  project = var.project_id
  role    = "roles/cloudsql.instanceUser"
  member  = "serviceAccount:${google_service_account.backend_deploy.email}"
}

# Le déployeur CI lance le job de migration AVEC --service-account=<SA deploy> :
# il doit pouvoir actAs sur ce SA (sinon refus au deploy du job Cloud Run).
resource "google_service_account_iam_member" "deployer_act_as_backend_deploy" {
  service_account_id = google_service_account.backend_deploy.name
  role               = "roles/iam.serviceAccountUser"
  member             = "serviceAccount:${var.deployer_service_account_email}"
}

resource "google_service_account_iam_member" "deployer_act_as_backend_runtime" {
  service_account_id = google_service_account.backend_runtime.name
  role               = "roles/iam.serviceAccountUser"
  member             = "serviceAccount:${var.deployer_service_account_email}"
}

# §1.4 Phase 1 (additif) — actAs SCOPÉS (remplacent le serviceAccountUser projet
# retiré en Phase 2).
resource "google_service_account_iam_member" "deployer_act_as_frontend_runtime" {
  service_account_id = google_service_account.frontend_runtime.name
  role               = "roles/iam.serviceAccountUser"
  member             = "serviceAccount:${var.deployer_service_account_email}"
}

resource "google_service_account_iam_member" "apply_act_as_backend_runtime" {
  service_account_id = google_service_account.backend_runtime.name
  role               = "roles/iam.serviceAccountUser"
  member             = "serviceAccount:${var.apply_service_account_email}"
}

resource "google_service_account_iam_member" "apply_act_as_frontend_runtime" {
  service_account_id = google_service_account.frontend_runtime.name
  role               = "roles/iam.serviceAccountUser"
  member             = "serviceAccount:${var.apply_service_account_email}"
}

resource "google_storage_bucket_iam_member" "public_read" {
  count  = var.allow_public_attachments_read ? 1 : 0
  bucket = google_storage_bucket.attachments.name
  role   = "roles/storage.objectViewer"
  member = "allUsers"
}
