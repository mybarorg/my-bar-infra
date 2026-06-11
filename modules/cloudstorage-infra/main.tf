resource "google_project_service" "kms" {
  project            = var.project_id
  service            = "cloudkms.googleapis.com"
  disable_on_destroy = false
}

# Clé CMEK dédiée au chiffrement du bucket de state Terraform
resource "google_kms_key_ring" "tfstate" {
  name     = "tfstate-keyring"
  location = var.region

  depends_on = [google_project_service.kms]
}

resource "google_kms_crypto_key" "tfstate" {
  name            = "tfstate-key"
  key_ring        = google_kms_key_ring.tfstate.id
  rotation_period = var.kms_rotation_period

  lifecycle {
    prevent_destroy = true
  }
}

# Le SA Terraform/CI gère le keyring et la clé (lecture au refresh + administration)
resource "google_kms_key_ring_iam_member" "terraform_sa_admin" {
  key_ring_id = google_kms_key_ring.tfstate.id
  role        = "roles/cloudkms.admin"
  member      = "serviceAccount:${var.terraform_sa_email}"
}

# Agent de service GCS du projet (doit pouvoir chiffrer/déchiffrer avec la clé)
data "google_storage_project_service_account" "gcs" {
  project = var.project_id
}

resource "google_kms_crypto_key_iam_member" "gcs_encrypter" {
  crypto_key_id = google_kms_crypto_key.tfstate.id
  role          = "roles/cloudkms.cryptoKeyEncrypterDecrypter"
  member        = "serviceAccount:${data.google_storage_project_service_account.gcs.email_address}"
}

resource "google_storage_bucket" "terraform_state" {
  name          = "${var.project_id}-terraform-state"
  location      = var.region
  force_destroy = false

  uniform_bucket_level_access = true
  public_access_prevention    = "enforced"

  versioning {
    enabled = true
  }

  encryption {
    default_kms_key_name = google_kms_crypto_key.tfstate.id
  }

  lifecycle {
    prevent_destroy = true
  }

  labels = {
    environment = "shared"
    managed_by  = "terraform"
  }

  # L'agent GCS doit avoir accès à la clé avant que le bucket ne l'utilise par défaut
  depends_on = [google_kms_crypto_key_iam_member.gcs_encrypter]
}

# Accès explicite au state : seul le SA Terraform/CI peut lire/écrire les objets
resource "google_storage_bucket_iam_member" "terraform_sa_object_admin" {
  bucket = google_storage_bucket.terraform_state.name
  role   = "roles/storage.objectAdmin"
  member = "serviceAccount:${var.terraform_sa_email}"
}

output "tfstate_bucket_name" {
  value       = google_storage_bucket.terraform_state.name
  description = "Nom du bucket GCS pour le state Terraform"
}

output "tfstate_kms_key" {
  value       = google_kms_crypto_key.tfstate.id
  description = "Clé KMS (CMEK) chiffrant le bucket de state."
}
