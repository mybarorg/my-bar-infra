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
