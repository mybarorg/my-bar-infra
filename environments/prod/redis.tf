resource "google_compute_network" "prod_private" {
  name                    = var.prod_private_network_name
  auto_create_subnetworks = false

  depends_on = [google_project_service.required]
}

resource "google_compute_subnetwork" "prod_private" {
  name          = var.prod_private_subnetwork_name
  ip_cidr_range = var.prod_private_subnetwork_cidr
  region        = var.region
  network       = google_compute_network.prod_private.id

  depends_on = [google_project_service.required]
}

# Plage réservée pour le Private Service Access (IP privée Cloud SQL)
resource "google_compute_global_address" "private_services" {
  name          = var.prod_private_services_range_name
  purpose       = "VPC_PEERING"
  address_type  = "INTERNAL"
  address       = var.prod_private_services_cidr
  prefix_length = var.prod_private_services_prefix_length
  network       = google_compute_network.prod_private.id

  depends_on = [google_project_service.required]
}

# Peering servicenetworking : permet aux services managés (Cloud SQL) d'obtenir une IP privée dans le VPC
resource "google_service_networking_connection" "private_services" {
  network                 = google_compute_network.prod_private.id
  service                 = "servicenetworking.googleapis.com"
  reserved_peering_ranges = [google_compute_global_address.private_services.name]

  depends_on = [google_project_service.required]
}

# Le SA déployeur (CI backend) déploie les révisions/jobs Cloud Run en Direct VPC
# egress -> il lui faut compute.subnetworks.use sur le subnet (rôle networkUser),
# scopé au subnet (moindre privilège).
resource "google_compute_subnetwork_iam_member" "deployer_network_user" {
  project    = var.project_id
  region     = var.region
  subnetwork = google_compute_subnetwork.prod_private.name
  role       = "roles/compute.networkUser"
  member     = "serviceAccount:${var.deployer_service_account_email}"
}

resource "google_redis_instance" "backend_cache" {
  name                    = "my-bar-backend-cache-prod"
  display_name            = "My Bar Backend Cache Prod"
  region                  = var.region
  location_id             = "${var.region}-b"
  alternative_location_id = "${var.region}-c"
  tier                    = "STANDARD_HA"
  memory_size_gb          = var.redis_memory_size_gb
  redis_version           = "REDIS_7_0"
  auth_enabled            = true
  transit_encryption_mode = "SERVER_AUTHENTICATION"
  authorized_network      = google_compute_network.prod_private.id
  reserved_ip_range       = var.prod_redis_reserved_ip_range

  lifecycle {
    prevent_destroy = true
  }

  depends_on = [google_project_service.required]
}
