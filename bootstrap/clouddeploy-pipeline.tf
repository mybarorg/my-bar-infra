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
# Stratégie STANDARD (100% à la nouvelle révision) pour l'instant. Le canary natif
# Cloud Deploy est une amélioration ultérieure (phase 7).
#
# La version de Skaffold est épinglée au release-create (CI, phase 5) :
#   gcloud deploy releases create ... --skaffold-version=2.13  (compat apiVersion v4beta11)
# =============================================================================

resource "google_clouddeploy_target" "dev" {
  name     = "dev"
  location = var.region
  project  = var.project_id

  run {
    location = "projects/${var.project_id}/locations/${var.region}"
  }

  execution_configs {
    usages          = ["RENDER", "DEPLOY", "PREDEPLOY", "POSTDEPLOY"]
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
    usages          = ["RENDER", "DEPLOY", "PREDEPLOY", "POSTDEPLOY"]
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
        standard {
          predeploy {
            actions = ["migrate-db"]
          }
        }
      }
    }

    stages {
      target_id = google_clouddeploy_target.prod.name
      profiles  = ["prod"]
      strategy {
        standard {
          predeploy {
            actions = ["migrate-db"]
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
