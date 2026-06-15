project_id = "mybar-472412"
region     = "europe-west1"
image_name = "europe-west1-docker.pkg.dev/mybar-472412/my-bar-frontend/my-bar-frontend:latest"

# Backend & Database
backend_image_name           = "europe-west1-docker.pkg.dev/mybar-472412/my-bar-backend/my-bar-backend:latest"
db_tier                      = "db-custom-2-7680"
db_name                      = "mybar_db"
db_user                      = "mybar_user"
db_password_rotation_version = 1

qr_code_method = "sha256"
app_url        = "https://api.my-bar.fr"
app_debug      = false
#Sentry
sentry_dsn         = "https://1ff922194eeccf6f04343966e4161aba@o4511224244797440.ingest.de.sentry.io/4511224246829136"
sentry_environment = "production"

# Auth
auth_jwt_token_expires_in           = "15m"
auth_refresh_token_expires_in       = "7d"
auth_forgot_token_expires_in        = "1h"
auth_confirm_email_token_expires_in = "1h"
app_cors_origin                     = "https://my-bar.fr"
google_client_id                    = "479729038685-5a5obh4o3ij19u8pcb95gjhm8nmjps6o.apps.googleusercontent.com"
allow_public_frontend               = true
allow_public_backend                = true
allow_public_attachments_read       = false
backend_invoker_members             = []
deployer_service_account_email      = "github-actions-deployer-prod@mybar-472412.iam.gserviceaccount.com"
apply_service_account_email         = "ci-terraform-prod@mybar-472412.iam.gserviceaccount.com"
clouddeploy_exec_sa_email           = "clouddeploy-exec-prod@mybar-472412.iam.gserviceaccount.com"
alert_notification_channels         = ["projects/mybar-472412/notificationChannels/8476921069726084385", "projects/mybar-472412/notificationChannels/14724270028576859973"]


mail_host            = "smtp.gmail.com"
mail_port            = "465"
mail_user            = "mybar.app.contact@gmail.com"
mail_ignore_tls      = false
mail_secure          = true
mail_require_tls     = true
mail_default_email   = "mybar.app.contact@gmail.com"
mail_default_name    = "No Reply"
mail_client_port     = ""
redis_memory_size_gb = 1

# Cloud Run scaling & resources — min=0 : scale-to-zero (pas d'instance facturée à vide, cold start au 1er appel)
backend_min_instances  = 0
backend_max_instances  = 10
backend_cpu_limit      = "1000m"
backend_memory_limit   = "1Gi"
frontend_min_instances = 0
frontend_max_instances = 5
frontend_cpu_limit     = "1000m"
frontend_memory_limit  = "512Mi"

# Load Balancer
frontend_domain = "my-bar.fr"
enable_cdn      = true

# Load Balancer & Cloud Armor
api_domain      = "api.my-bar.fr"
vpn_cidr_ranges = ["35.210.225.204/32"]

# OWASP WAF en preview (non bloquant) ; passer à false pour activer l'enforcement après observation des logs
waf_preview = true

# Observabilité — chemin sondé par l'uptime check de l'API (doit renvoyer un 2xx, public)
api_uptime_path = "/health"
