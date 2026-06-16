# =============================================================================
# Pont Cloud Deploy -> GitHub Release  (publication automatique de l'APK)
#
# Objectif : à chaque rollout PROD du pipeline frontend qui réussit (état Rollout
# SUCCEEDED), créer une GitHub Release `prod-<sha7>` pointant sur le commit promu.
# La release `published` déclenche `release-apk.yml` (repo frontend) qui builde et
# publie l'APK -> l'APK disponible correspond exactement à l'octet en prod.
#
# Chaîne :
#   Console Cloud Deploy (promotion prod manuelle)
#     -> Rollout SUCCEEDED
#     -> notification Pub/Sub topic `clouddeploy-resources`
#     -> push subscription FILTRÉE (ResourceType=Rollout, pipeline=frontend, target=prod)
#     -> Cloud Function v2 (ce pont) : GetRollout (state==SUCCEEDED) + GetRelease
#        (annotation commit-sha) -> crée la GitHub Release via la GitHub App.
#
# Placé en bootstrap : le topic Cloud Deploy est projet-global et le pont est lié au
# delivery pipeline frontend, lui aussi défini en bootstrap (clouddeploy-pipeline-frontend.tf).
# =============================================================================

variable "github_app_id" {
  description = "App ID de la GitHub App mybar-release-bot (Settings > Developer settings > GitHub Apps)."
  type        = string
}

variable "github_app_installation_id" {
  description = "Installation ID de la GitHub App mybar-release-bot sur l'org/le repo frontend."
  type        = string
}

locals {
  frontend_pipeline = "my-bar-frontend" # cf. google_clouddeploy_delivery_pipeline.frontend
  prod_target       = "prod"            # cf. google_clouddeploy_target.prod

  bridge_apis = toset([
    "cloudfunctions.googleapis.com",
    "run.googleapis.com",
    "cloudbuild.googleapis.com",
    "artifactregistry.googleapis.com",
    "pubsub.googleapis.com",
    "secretmanager.googleapis.com",
  ])

  # Agents de service Google (robots) du projet.
  clouddeploy_agent = "serviceAccount:service-${data.google_project.this.number}@gcp-sa-clouddeploy.iam.gserviceaccount.com"
  pubsub_agent      = "serviceAccount:service-${data.google_project.this.number}@gcp-sa-pubsub.iam.gserviceaccount.com"
}

# --- APIs requises par la fonction (build + run + déclenchement) -------------
resource "google_project_service" "bridge" {
  for_each           = local.bridge_apis
  project            = var.project_id
  service            = each.value
  disable_on_destroy = false
}

# --- Identités dédiées (moindre privilège) ----------------------------------
# Identité d'exécution de la fonction : lit Cloud Deploy + le secret de la clé App.
resource "google_service_account" "bridge_runtime" {
  account_id   = "gcf-cd-gh-bridge"
  display_name = "Cloud Deploy -> GitHub bridge (runtime)"
}

# Identité utilisée par la push subscription pour s'authentifier (OIDC) auprès de la fonction.
resource "google_service_account" "bridge_pubsub" {
  account_id   = "cd-gh-bridge-invoker"
  display_name = "Cloud Deploy -> GitHub bridge (Pub/Sub invoker)"
}

# Le runtime lit l'état des rollouts/releases Cloud Deploy (lecture seule projet).
resource "google_project_iam_member" "bridge_runtime_clouddeploy_viewer" {
  project = var.project_id
  role    = "roles/clouddeploy.viewer"
  member  = "serviceAccount:${google_service_account.bridge_runtime.email}"
}

# --- Secret : clé privée de la GitHub App mybar-release-bot ------------------
# Conteneur géré par Terraform ; la VALEUR (PEM) est chargée HORS TF (comme le
# secret mail prod) pour ne jamais figurer dans le state :
#   gcloud secrets versions add mybar-release-bot-private-key \
#     --data-file=./mybar-release-bot.<date>.private-key.pem
resource "google_secret_manager_secret" "release_bot_key" {
  secret_id = "mybar-release-bot-private-key"
  replication {
    auto {}
  }
}

resource "google_secret_manager_secret_iam_member" "bridge_runtime_key_accessor" {
  secret_id = google_secret_manager_secret.release_bot_key.secret_id
  role      = "roles/secretmanager.secretAccessor"
  member    = "serviceAccount:${google_service_account.bridge_runtime.email}"
}

# --- Source de la fonction (zip -> GCS) --------------------------------------
resource "google_storage_bucket" "gcf_source" {
  name                        = "${var.project_id}-gcf-source"
  location                    = var.region
  uniform_bucket_level_access = true
  force_destroy               = true
}

data "archive_file" "bridge" {
  type        = "zip"
  source_dir  = "${path.module}/functions/clouddeploy-github-bridge"
  output_path = "${path.module}/.build/clouddeploy-github-bridge.zip"
}

resource "google_storage_bucket_object" "bridge_source" {
  # Le hash dans le nom force le redéploiement de la fonction à chaque changement de code.
  name   = "clouddeploy-github-bridge/${data.archive_file.bridge.output_md5}.zip"
  bucket = google_storage_bucket.gcf_source.name
  source = data.archive_file.bridge.output_path
}

# Le build de la fonction (Cloud Build, gen2) s'exécute sous le SA de build par
# défaut = le SA Compute par défaut. Avec la policy d'org
# `iam.automaticIamGrantsForDefaultServiceAccounts` active, ce SA ne reçoit AUCUN
# rôle automatiquement -> le build échoue ("missing permission on the build service
# account"). On lui accorde explicitement le rôle builder (build + push Artifact
# Registry + logs + lecture de la source GCS).
resource "google_project_iam_member" "gcf_build_builder" {
  project = var.project_id
  role    = "roles/cloudbuild.builds.builder"
  member  = "serviceAccount:${data.google_project.this.number}-compute@developer.gserviceaccount.com"

  depends_on = [google_project_service.bridge]
}

# --- Cloud Function v2 (le pont) ---------------------------------------------
resource "google_cloudfunctions2_function" "bridge" {
  name     = "clouddeploy-github-bridge"
  location = var.region

  build_config {
    runtime     = "nodejs22"
    entry_point = "handler"
    source {
      storage_source {
        bucket = google_storage_bucket.gcf_source.name
        object = google_storage_bucket_object.bridge_source.name
      }
    }
  }

  service_config {
    available_memory      = "256Mi"
    timeout_seconds       = 120
    max_instance_count    = 3
    min_instance_count    = 0
    service_account_email = google_service_account.bridge_runtime.email
    # Pas d'allUsers : la fonction n'est invocable que par l'identité de la subscription
    # (roles/run.invoker scopé ci-dessous). L'ingress reste ALLOW_ALL car le push
    # Pub/Sub arrive via l'edge Google (trafic non "interne").
    ingress_settings = "ALLOW_ALL"

    environment_variables = {
      GITHUB_OWNER               = var.github_owner
      GITHUB_REPO                = var.frontend_repo
      GITHUB_APP_ID              = var.github_app_id
      GITHUB_APP_INSTALLATION_ID = var.github_app_installation_id
      PROD_TARGET                = local.prod_target
    }

    secret_environment_variables {
      key        = "GITHUB_APP_PRIVATE_KEY"
      project_id = var.project_id
      secret     = google_secret_manager_secret.release_bot_key.secret_id
      version    = "latest"
    }
  }

  depends_on = [
    google_project_service.bridge,
    google_project_iam_member.gcf_build_builder,
  ]
}

# La subscription (OIDC) doit pouvoir invoquer le service Cloud Run sous-jacent (gen2).
resource "google_cloud_run_v2_service_iam_member" "bridge_invoker" {
  project  = var.project_id
  location = var.region
  name     = google_cloudfunctions2_function.bridge.name
  role     = "roles/run.invoker"
  member   = "serviceAccount:${google_service_account.bridge_pubsub.email}"
}

# --- Pub/Sub : topic Cloud Deploy + push subscription filtrée ----------------
# Cloud Deploy publie sur un topic nommé EXACTEMENT `clouddeploy-resources`. S'il a
# déjà été auto-créé par Cloud Deploy, importer avant l'apply :
#   terraform import google_pubsub_topic.clouddeploy_resources \
#     projects/<project>/topics/clouddeploy-resources
resource "google_pubsub_topic" "clouddeploy_resources" {
  name = "clouddeploy-resources"
}

# L'agent de service Cloud Deploy publie sur le topic.
resource "google_pubsub_topic_iam_member" "clouddeploy_publisher" {
  topic  = google_pubsub_topic.clouddeploy_resources.name
  role   = "roles/pubsub.publisher"
  member = local.clouddeploy_agent
}

# L'agent de service Pub/Sub forge les jetons OIDC du push -> tokenCreator sur l'invoker.
resource "google_service_account_iam_member" "pubsub_token_creator" {
  service_account_id = google_service_account.bridge_pubsub.name
  role               = "roles/iam.serviceAccountTokenCreator"
  member             = local.pubsub_agent
}

resource "google_pubsub_subscription" "bridge" {
  name  = "clouddeploy-github-bridge"
  topic = google_pubsub_topic.clouddeploy_resources.name

  # Filtrage côté Pub/Sub : seuls les Rollouts du pipeline frontend vers la target
  # prod atteignent la fonction (réduit les invocations ; l'état SUCCEEDED est
  # revérifié dans la fonction).
  filter = "attributes.ResourceType = \"Rollout\" AND attributes.DeliveryPipelineId = \"${local.frontend_pipeline}\" AND attributes.TargetId = \"${local.prod_target}\""

  ack_deadline_seconds = 60

  push_config {
    push_endpoint = google_cloudfunctions2_function.bridge.service_config[0].uri
    oidc_token {
      service_account_email = google_service_account.bridge_pubsub.email
      audience              = google_cloudfunctions2_function.bridge.service_config[0].uri
    }
  }

  retry_policy {
    minimum_backoff = "10s"
    maximum_backoff = "600s"
  }

  expiration_policy {
    ttl = "" # ne jamais expirer
  }

  depends_on = [
    google_cloud_run_v2_service_iam_member.bridge_invoker,
    google_service_account_iam_member.pubsub_token_creator,
  ]
}

# =============================================================================
# Outputs
# =============================================================================
output "clouddeploy_github_bridge_function" {
  value       = google_cloudfunctions2_function.bridge.name
  description = "Nom de la Cloud Function du pont Cloud Deploy -> GitHub."
}

output "release_bot_key_secret_id" {
  value       = google_secret_manager_secret.release_bot_key.secret_id
  description = "Secret Manager où charger (hors TF) la clé privée PEM de la GitHub App."
}
