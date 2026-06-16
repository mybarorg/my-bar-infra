project_id         = "mybar-472412"
region             = "europe-west1"
terraform_sa_email = "ci-terraform-dev@mybar-472412.iam.gserviceaccount.com"
deployer_sa_email  = "github-actions-deployer@mybar-472412.iam.gserviceaccount.com"
github_owner       = "mybarorg"

# Environnements GitHub nommés "dev"/"prod" (claim assertion.environment du sub OIDC).
# Le SA prod n'est impersonnable que par les runs ciblant cet environnement (cf. bootstrap/wif.tf).
github_environment_prod = "prod"

github_app_id              = 4062205
github_app_installation_id = 140749184
