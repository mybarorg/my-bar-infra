project_id = "mybar-472412"
region     = "europe-west1"
image_name = "europe-west1-docker.pkg.dev/mybar-472412/my-bar-frontend-prod/my-bar-frontend-prod:latest"

# Backend & Database
backend_image_name           = "europe-west1-docker.pkg.dev/mybar-472412/my-bar-backend-prod/my-bar-backend-prod:latest"
db_name                      = "mybar_db"
db_user                      = "mybar_user"
db_password_rotation_version = 1

# TODO: update redis for prod
redis_host        = "redis-13297.c335.europe-west2-1.gce.cloud.redislabs.com"
redis_port        = "13297"
redis_tls_enabled = true
qr_code_method    = "sha256"
app_url           = "https://api.my-bar.fr"
app_debug         = false
#Sentry
sentry_dsn         = "https://1ff922194eeccf6f04343966e4161aba@o4511224244797440.ingest.de.sentry.io/4511224246829136"
sentry_environment = "production"

# Auth
auth_jwt_token_expires_in           = "15m"
auth_refresh_token_expires_in       = "7d"
auth_forgot_token_expires_in        = "1h"
auth_confirm_email_token_expires_in = "1h"
app_cors_origin                     = "https://my-bar-frontend-prod-479729038685.europe-west1.run.app"
google_client_id                    = "479729038685-1vabc27ugk365ec5fsmls2n3odua59ii.apps.googleusercontent.com"
allow_public_frontend               = true
allow_public_backend                = true
allow_public_attachments_read       = false
backend_invoker_members             = []

mail_host          = "smtp.example.com"
mail_port          = "587"
mail_user          = ""
mail_ignore_tls    = false
mail_secure        = false
mail_require_tls   = true
mail_default_email = "noreply@example.com"
mail_default_name  = "No Reply"
mail_client_port   = ""

# Domain mapping frontend
frontend_domain = "my-bar.fr"

# Load Balancer & Cloud Armor
api_domain      = "api.my-bar.fr"
vpn_cidr_ranges = ["35.210.225.204/32"]

