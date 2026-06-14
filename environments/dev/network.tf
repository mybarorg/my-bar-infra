# Réseau privé dev : VPC dédié + Private Service Access pour l'IP privée Cloud SQL,
# et subnet pour le Direct VPC egress du backend Cloud Run (parité avec prod).
# Le Redis dev reste externe (redislabs) : joignable via l'egress public, car le
# backend est configuré en vpc_egress = "private-ranges-only" (seul le trafic vers
# les plages privées passe par le VPC).

resource "google_project_service" "servicenetworking" {
  project            = var.project_id
  service            = "servicenetworking.googleapis.com"
  disable_on_destroy = false
}

resource "google_compute_network" "dev_private" {
  name                    = var.dev_private_network_name
  auto_create_subnetworks = false
}

resource "google_compute_subnetwork" "dev_private" {
  name          = var.dev_private_subnetwork_name
  ip_cidr_range = var.dev_private_subnetwork_cidr
  region        = var.region
  network       = google_compute_network.dev_private.id
}

# Plage réservée pour le Private Service Access (IP privée Cloud SQL)
resource "google_compute_global_address" "private_services" {
  name          = var.dev_private_services_range_name
  purpose       = "VPC_PEERING"
  address_type  = "INTERNAL"
  address       = var.dev_private_services_cidr
  prefix_length = var.dev_private_services_prefix_length
  network       = google_compute_network.dev_private.id
}

# Peering servicenetworking : permet à Cloud SQL d'obtenir une IP privée dans le VPC
resource "google_service_networking_connection" "private_services" {
  network                 = google_compute_network.dev_private.id
  service                 = "servicenetworking.googleapis.com"
  reserved_peering_ranges = [google_compute_global_address.private_services.name]

  depends_on = [google_project_service.servicenetworking]
}

# Le SA déployeur (CI backend) déploie les révisions/jobs Cloud Run en Direct VPC
# egress -> il lui faut compute.subnetworks.use sur le subnet (rôle networkUser),
# scopé au subnet (moindre privilège).
resource "google_compute_subnetwork_iam_member" "deployer_network_user" {
  project    = var.project_id
  region     = var.region
  subnetwork = google_compute_subnetwork.dev_private.name
  role       = "roles/compute.networkUser"
  member     = "serviceAccount:${var.deployer_service_account_email}"
}
