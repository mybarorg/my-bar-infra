project_id = "mybar-472412"
region     = "europe-west1"
image_name = "europe-west1-docker.pkg.dev/mybar-472412/my-bar-frontend-dev/my-bar-frontend-dev:latest"

# Backend & Database
backend_image_name = "europe-west1-docker.pkg.dev/mybar-472412/my-bar-backend-dev/my-bar-backend-dev:latest"
db_name           = "mybar_db"
db_user           = "mybar_user"
db_password       = "super-secure-password" # CHANGE THIS IN PRODUCTION

redis_host     = "redis-13297.c335.europe-west2-1.gce.cloud.redislabs.com"
redis_port     = "13297"
redis_password = "qaTvHLCtzwchutuDLTp8LJXYBJck6sv7"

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

vite_google_client_id = "479729038685-1vabc27ugk365ec5fsmls2n3odua59ii.apps.googleusercontent.com"
vite_google_maps_api_key = "AIzaSyDTh95ynhTtnYvK2B9P6eB0XvmxhmP1wbM"
vite_api_url = "https://my-bar-backend-dev-479729038685.europe-west1.run.app"
