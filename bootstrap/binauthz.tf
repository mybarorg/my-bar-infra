# =============================================================================
# Binary Authorization (Phase 7) — exige une image ATTESTÉE par build.yml en prod.
#
# Remplace la garde de provenance perdue avec deploy-prod.yml (cosign + ancestry).
# Modèle : attestor adossé à une clé KMS asymétrique. La CI build (build.yml) crée une
# attestation signée KMS pour le digest ; le service Cloud Run prod (annoté
# `run.googleapis.com/binary-authorization: default`, cf. repo backend) est admis
# seulement si une attestation valide existe pour son image.
#
# Rollout AUDIT-FIRST : la policy démarre en DRYRUN_AUDIT_LOG_ONLY (logue sans bloquer).
# Le passage à ENFORCED_BLOCK_AND_AUDIT_LOG se fait dans un second temps (Phase 7 / PR-4),
# une fois confirmé que les images promues sont bien attestées.
#
# Périmètre : la policy est un singleton projet, mais Cloud Run n'évalue QUE les services
# qui activent l'annotation -> seul `my-bar-backend-prod` est concerné (dev/frontend non).
# =============================================================================

resource "google_project_service" "binauthz" {
  project            = var.project_id
  service            = "binaryauthorization.googleapis.com"
  disable_on_destroy = false
}

resource "google_project_service" "containeranalysis" {
  project            = var.project_id
  service            = "containeranalysis.googleapis.com"
  disable_on_destroy = false
}

# --- Droits du SA d'apply (bootstrap) pour les types de ressources binauthz ---
# Resource DÉDIÉ (et non un ajout au for_each terraform_bootstrap_sa_roles) : Terraform
# le voit comme « à créer » et défère donc la lecture de la data source (clé publique) à
# l'APPLY, après la création du binding. Sans ça, la data source est lue au PLAN et
# échoue (403) avant que le rôle ne soit accordé -> le binding n'est jamais posé.
# Propagation IAM : si le 1er apply renvoie un 403 sur la data source juste après la
# création du binding, un 2e apply passe (le binding persiste).
resource "google_project_iam_member" "bootstrap_binauthz" {
  for_each = toset([
    "roles/cloudkms.publicKeyViewer",        # lire la clé publique de l'attestor
    "roles/containeranalysis.notes.editor",  # créer la note d'attestation
    "roles/binaryauthorization.policyAdmin", # gérer la policy + l'attestor
  ])
  project = var.project_id
  role    = each.value
  member  = "serviceAccount:${google_service_account.ci_terraform_bootstrap.email}"
}

# --- Clé KMS asymétrique de signature des attestations ---
# (cloudkms.googleapis.com est déjà activé par le module cloudstorage-infra.)
resource "google_kms_key_ring" "binauthz" {
  name     = "binauthz-keyring"
  location = var.region
}

resource "google_kms_crypto_key" "attestor" {
  name     = "my-bar-backend-attestor"
  key_ring = google_kms_key_ring.binauthz.id
  purpose  = "ASYMMETRIC_SIGN"

  version_template {
    algorithm        = "EC_SIGN_P256_SHA256"
    protection_level = "SOFTWARE"
  }

  lifecycle {
    prevent_destroy = true
  }
}

# Clé publique de la version 1 (lue après création + droits du SA d'apply -> depends_on).
data "google_kms_crypto_key_version" "attestor" {
  crypto_key = google_kms_crypto_key.attestor.id
  version    = 1
  depends_on = [
    google_kms_crypto_key.attestor,
    google_project_iam_member.bootstrap_binauthz, # cloudkms.publicKeyViewer
  ]
}

# --- Note Container Analysis + attestor ---
resource "google_container_analysis_note" "attestor" {
  name    = "my-bar-backend-attestor-note"
  project = var.project_id

  attestation_authority {
    hint {
      human_readable_name = "MyBar backend build attestor"
    }
  }

  depends_on = [
    google_project_service.containeranalysis,
    google_project_iam_member.bootstrap_binauthz, # containeranalysis.notes.editor
  ]
}

resource "google_binary_authorization_attestor" "build" {
  name    = "my-bar-backend-build"
  project = var.project_id

  attestation_authority_note {
    note_reference = google_container_analysis_note.attestor.name

    public_keys {
      id = data.google_kms_crypto_key_version.attestor.id
      pkix_public_key {
        public_key_pem = data.google_kms_crypto_key_version.attestor.public_key[0].pem
        # EC_SIGN_P256_SHA256 (KMS) == ECDSA_P256_SHA256 (enum Binary Authorization).
        signature_algorithm = "ECDSA_P256_SHA256"
      }
    }
  }

  depends_on = [
    google_project_service.binauthz,
    google_project_iam_member.bootstrap_binauthz, # binaryauthorization.policyAdmin
  ]
}

# --- Policy projet (singleton) : REQUIRE_ATTESTATION, DRYRUN d'abord ---
resource "google_binary_authorization_policy" "policy" {
  project = var.project_id

  # Laisse passer les images système gérées par Google (proxy/sidecars éventuels).
  global_policy_evaluation_mode = "ENABLE"

  default_admission_rule {
    evaluation_mode  = "REQUIRE_ATTESTATION"
    enforcement_mode = "DRYRUN_AUDIT_LOG_ONLY" # PR-4 : ENFORCED_BLOCK_AND_AUDIT_LOG
    require_attestations_by = [
      google_binary_authorization_attestor.build.name,
    ]
  }

  depends_on = [
    google_project_service.binauthz,
    google_project_iam_member.bootstrap_binauthz, # binaryauthorization.policyAdmin
  ]
}

# --- IAM : la CI build (SA déployeur dev = identité de build.yml) crée les attestations ---
# Signer avec la clé + attacher une occurrence à la note + lire l'attestor.
resource "google_kms_crypto_key_iam_member" "build_signer" {
  crypto_key_id = google_kms_crypto_key.attestor.id
  role          = "roles/cloudkms.signerVerifier"
  member        = "serviceAccount:${var.deployer_sa_email}"
}

resource "google_container_analysis_note_iam_member" "build_attacher" {
  project = var.project_id
  note    = google_container_analysis_note.attestor.name
  role    = "roles/containeranalysis.notes.attacher"
  member  = "serviceAccount:${var.deployer_sa_email}"
}

resource "google_project_iam_member" "build_attestor_viewer" {
  project = var.project_id
  role    = "roles/binaryauthorization.attestorsViewer"
  member  = "serviceAccount:${var.deployer_sa_email}"
}

# =============================================================================
# Outputs — valeurs à reporter dans build.yml (attestation sign-and-create)
# =============================================================================
output "binauthz_attestor" {
  value       = google_binary_authorization_attestor.build.name
  description = "Attestor Binary Authorization référencé par build.yml."
}

output "binauthz_kms_key" {
  value = {
    keyring  = google_kms_key_ring.binauthz.name
    key      = google_kms_crypto_key.attestor.name
    location = var.region
    version  = 1
  }
  description = "Clé KMS de signature des attestations (pour build.yml)."
}
