project_id = "mybar-472412"
region     = "europe-west1"
image_name = "europe-west1-docker.pkg.dev/mybar-472412/my-bar-frontend/my-bar-frontend:latest"

# Backend & Database
backend_image_name           = "europe-west1-docker.pkg.dev/mybar-472412/my-bar-backend/my-bar-backend:latest"
db_name                      = "mybar_db"
db_user                      = "mybar_user"
db_password_rotation_version = 1

redis_host        = "redis-18300.c304.europe-west1-2.gce.cloud.redislabs.com"
redis_port        = "18300"
redis_tls_enabled = false
qr_code_method    = "sha256"
app_url           = "https://api-dev.my-bar.fr"
app_debug         = false
#Sentry
sentry_dsn         = "https://1ff922194eeccf6f04343966e4161aba@o4511224244797440.ingest.de.sentry.io/4511224246829136"
sentry_environment = "development"

# Auth
auth_jwt_token_expires_in           = "15m"
auth_refresh_token_expires_in       = "7d"
auth_forgot_token_expires_in        = "1h"
auth_confirm_email_token_expires_in = "1h"
app_cors_origin                     = "*"
google_client_id                    = "479729038685-1vabc27ugk365ec5fsmls2n3odua59ii.apps.googleusercontent.com"
allow_public_frontend               = true
allow_public_backend                = true
allow_public_attachments_read       = false
backend_invoker_members             = []

deployer_service_account_email = "github-actions-deployer@mybar-472412.iam.gserviceaccount.com"
apply_service_account_email    = "ci-terraform-dev@mybar-472412.iam.gserviceaccount.com"
clouddeploy_exec_sa_email      = "clouddeploy-exec-dev@mybar-472412.iam.gserviceaccount.com"

# Mail (Mailhog in dev)
mail_host          = "smtp.gmail.com"
mail_port          = "465"
mail_user          = "mybar.app.contact@gmail.com"
mail_ignore_tls    = false
mail_secure        = true
mail_require_tls   = true
mail_default_name  = "No Reply"
mail_default_email = "mybar.app.contact@gmail.com"

# Load Balancer
frontend_domain = "dev.my-bar.fr"

# Load Balancer & Cloud Armor
api_domain      = "api-dev.my-bar.fr"
vpn_cidr_ranges = ["35.210.225.204/32"]


