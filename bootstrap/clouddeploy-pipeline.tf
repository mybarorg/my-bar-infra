# =============================================================================
# Google Cloud Deploy — delivery pipeline + targets (Phase 3)
#
# Pipeline `my-bar-backend` : dev (auto) -> prod (approbation manuelle).
#   - chaque target déploie via SON SA d'exécution (clouddeploy-exec-<env>, phase 0) ;
#   - chaque stage sélectionne le PROFIL skaffold de l'env (manifeste service.<env>.yaml) ;
#   - hook predeploy `migrate-db` (défini dans skaffold.yaml du repo backend) rejoué à
#     chaque rollout -> migrations DB avant la bascule, y compris à la promotion prod ;
#   - prod : `require_approval = true` -> gate humain (rôles operator/approver, phase 0).
#
# Stratégies (phase 7) :
#   - dev  : STANDARD (100%) + predeploy migrate-db + verify (révision Ready).
#   - prod : CANARY 10% -> 100% + predeploy migrate-db + verify à chaque phase.
# Les jobs verify exigent l'usage VERIFY dans execution_configs (cf. targets).
# =============================================================================

resource "google_clouddeploy_target" "dev" {
  name     = "dev"
  location = var.region
  project  = var.project_id

  run {
    location = "projects/${var.project_id}/locations/${var.region}"
  }

  execution_configs {
    usages          = ["RENDER", "DEPLOY", "PREDEPLOY", "POSTDEPLOY", "VERIFY"]
    service_account = google_service_account.clouddeploy_exec_dev.email
  }

  require_approval = false

  depends_on = [google_project_iam_member.ci_terraform_bootstrap_roles]
}

resource "google_clouddeploy_target" "prod" {
  name     = "prod"
  location = var.region
  project  = var.project_id

  run {
    location = "projects/${var.project_id}/locations/${var.region}"
  }

  execution_configs {
    usages          = ["RENDER", "DEPLOY", "PREDEPLOY", "POSTDEPLOY", "VERIFY"]
    service_account = google_service_account.clouddeploy_exec_prod.email
  }

  # Gate humain : la promotion vers prod attend une approbation (console Cloud Deploy).
  require_approval = true

  depends_on = [google_project_iam_member.ci_terraform_bootstrap_roles]
}

resource "google_clouddeploy_delivery_pipeline" "backend" {
  name     = "my-bar-backend"
  location = var.region
  project  = var.project_id

  serial_pipeline {
    stages {
      target_id = google_clouddeploy_target.dev.name
      profiles  = ["dev"]
      strategy {
        # dev : bascule directe 100% (itération rapide) + migrations + verify post-rollout.
        standard {
          predeploy {
            actions = ["migrate-db"]
          }
          verify = true # exécute la stanza `verify` de skaffold.yaml (révision Ready)
        }
      }
    }

    stages {
      target_id = google_clouddeploy_target.prod.name
      profiles  = ["prod"]
      strategy {
        # prod : déploiement canary 10% -> 100%. migrate-db en predeploy (une fois, avant la
        # phase 10%) ; verify à chaque phase. Cloud Run gère le split de trafic (le module
        # cloudrun-nest a `ignore_changes = [traffic]` -> pas de conflit Terraform).
        # ⚠️ impose des migrations rétro-compatibles (l'ancienne révision sert 90% du trafic).
        canary {
          runtime_config {
            cloud_run {
              automatic_traffic_control = true
            }
          }
          canary_deployment {
            percentages = [10]
            verify      = true
            predeploy {
              actions = ["migrate-db"]
            }
          }
        }
      }
    }
  }

  depends_on = [google_project_iam_member.ci_terraform_bootstrap_roles]
}

output "clouddeploy_pipeline" {
  value       = google_clouddeploy_delivery_pipeline.backend.name
  description = "Delivery pipeline Cloud Deploy du backend (dev -> prod)."
}
