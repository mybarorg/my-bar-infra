project_id = "mybar-472412"
region     = "europe-west1"
image_name = "europe-west1-docker.pkg.dev/mybar-472412/my-bar-frontend-prod/my-bar-frontend-prod:latest"

# Backend & Database
backend_image_name = "europe-west1-docker.pkg.dev/mybar-472412/my-bar-backend-prod/my-bar-backend-prod:latest"
db_name           = "mybar_db"
db_user           = "mybar_user"
db_password       = "super-secure-password" # CHANGE THIS IN PRODUCTION

# TODO: update redis for prod
redis_host     = "redis-13297.c335.europe-west2-1.gce.cloud.redislabs.com"
redis_port     = "13297"
redis_password = "qaTvHLCtzwchutuDLTp8LJXYBJck6sv7"
redis_tls_enabled = false

# Auth
auth_jwt_secret                   = "super-secret-jwt-key"
auth_jwt_token_expires_in         = "15m"
auth_refresh_secret               = "super-secret-refresh-key"
auth_refresh_token_expires_in     = "7d"
auth_forgot_secret                = "super-secret-forgot-key"
auth_forgot_token_expires_in      = "1h"
auth_confirm_email_secret         = "super-secret-confirm-email-key"
auth_confirm_email_token_expires_in = "1h"
admin_session_secret              = "secret"
admin_cookie_password             = "secret"
app_cors_origin                   = "https://my-bar-frontend-prod-479729038685.europe-west1.run.app"
google_client_id                  = "479729038685-1vabc27ugk365ec5fsmls2n3odua59ii.apps.googleusercontent.com"
