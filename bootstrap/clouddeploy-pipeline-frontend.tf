# =============================================================================
# Google Cloud Deploy — delivery pipeline FRONTEND
#
# Pipeline `my-bar-frontend` : dev (auto) -> prod (approbation manuelle).
# Calqué sur le pipeline backend (clouddeploy-pipeline.tf) mais SANS hook de
# migration (le frontend n'a pas de base de données).
#
#   - réutilise les MÊMES targets `dev` / `prod` que le backend (un target Cloud
#     Deploy peut servir plusieurs pipelines) -> mêmes SA d'exécution, même gate
#     d'approbation prod ;
#   - chaque stage sélectionne le PROFIL skaffold de l'env (manifeste service.<env>.yaml
#     du repo frontend) ;
#   - dev  : STANDARD (100%) + verify (révision Ready) ;
#   - prod : CANARY 10% -> 100% + verify à chaque phase.
#
# Le SA déployeur (roles/clouddeploy.releaser), l'actAs deployer->exec et le grant
# du bucket de staging sont déjà accordés au niveau projet (clouddeploy.tf) -> réutilisés.
# L'actAs exec -> runtime frontend vit dans les states env (environments/{dev,prod}/clouddeploy.tf).
# =============================================================================

resource "google_clouddeploy_delivery_pipeline" "frontend" {
  name     = "my-bar-frontend"
  location = var.region
  project  = var.project_id

  serial_pipeline {
    stages {
      target_id = google_clouddeploy_target.dev.name
      profiles  = ["dev"]
      strategy {
        # dev : bascule directe 100% (itération rapide) + verify post-rollout.
        standard {
          verify = true # exécute la stanza `verify` de skaffold.yaml (révision Ready)
        }
      }
    }

    stages {
      target_id = google_clouddeploy_target.prod.name
      profiles  = ["prod"]
      strategy {
        # prod : déploiement canary 10% -> 100% ; verify à chaque phase. Cloud Run gère le
        # split de trafic (le module cloudrun-react a `ignore_changes = [traffic]` -> pas de
        # conflit Terraform).
        canary {
          runtime_config {
            cloud_run {
              automatic_traffic_control = true
            }
          }
          canary_deployment {
            percentages = [10]
            verify      = true
          }
        }
      }
    }
  }

  depends_on = [google_project_iam_member.ci_terraform_bootstrap_roles]
}

output "clouddeploy_pipeline_frontend" {
  value       = google_clouddeploy_delivery_pipeline.frontend.name
  description = "Delivery pipeline Cloud Deploy du frontend (dev -> prod)."
}
