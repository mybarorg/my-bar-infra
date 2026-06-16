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
# qui activent l'annotation -> `my-bar-backend-prod` ET `my-bar-frontend-prod` sont concernés
# (services dev non annotés).
#
# ATTESTOR PARTAGÉ backend + frontend : un seul attestor (`my-bar-backend-build`, nom
# historique) garde les deux services prod. C'est imposé par la sémantique de
# `require_attestations_by` (ET logique : une image doit porter une attestation de TOUS les
# attestors listés). Un attestor par service casserait l'autre (l'image backend n'aurait pas
# d'attestation « frontend » et serait refusée, et inversement). Les deux build.yml signent
# donc avec la MÊME clé KMS. Les ressources ne sont pas renommées (clé en prevent_destroy +
# clé publique figée ; un renommage forcerait une recréation invalidant les attestations).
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

# --- Droits du SA d'apply (bootstrap) pour créer les ressources binauthz ---
# (Pas de droit `cloudkms.publicKeyViewer` requis : la clé publique de l'attestor est
# inscrite en littéral ci-dessous, donc jamais lue par Terraform. Cf. local.attestor_pem.)
resource "google_project_iam_member" "bootstrap_binauthz" {
  for_each = toset([
    "roles/containeranalysis.admin",            # créer la note + gérer son IAM (notes.setIamPolicy)
    "roles/binaryauthorization.policyAdmin",    # gérer la policy projet
    "roles/binaryauthorization.attestorsAdmin", # créer/gérer l'attestor (policyAdmin ne le couvre pas)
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

# Clé publique de la version 1 de la clé KMS, inscrite en LITTÉRAL.
# Raison : le `terraform plan` tourne sous le SA read-only `ci-tf-plan` (WIF_SA_PLAN),
# qui n'a pas (et ne doit pas avoir) `cloudkms.cryptoKeyVersions.viewPublicKey`. Une data
# source `google_kms_crypto_key_version` est lue AU PLAN -> 403 systématique et circulaire.
# La clé publique n'est pas un secret ; on la fige ici (clé en prevent_destroy, non rotée).
# Régénérer si la clé change :
#   gcloud kms keys versions get-public-key 1 --key=my-bar-backend-attestor \
#     --keyring=binauthz-keyring --location=europe-west1 --project=mybar-472412
locals {
  attestor_pem = <<EOT
-----BEGIN PUBLIC KEY-----
MFkwEwYHKoZIzj0CAQYIKoZIzj0DAQcDQgAE650Or64sN3t0Jh5skiBShn5ezhGn
WTnn3KxRarVyOn5XtYD1xOmRh81GmpSTjlJYrh7MTMkY6bFloqDeGMP8Hg==
-----END PUBLIC KEY-----
EOT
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
      # id = URL exacte de la key version telle que `gcloud ... sign-and-create --keyversion`
      # la référence dans l'attestation (préfixe //cloudkms.googleapis.com/v1/). Doit matcher
      # au caractère près, sinon l'attestation n'est pas reconnue par l'attestor.
      id = "//cloudkms.googleapis.com/v1/${google_kms_crypto_key.attestor.id}/cryptoKeyVersions/1"
      pkix_public_key {
        public_key_pem = local.attestor_pem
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
    evaluation_mode = "REQUIRE_ATTESTATION"
    # ENFORCED : un déploiement Cloud Run prod (annoté binary-authorization=default) dont
    # l'image n'est pas attestée par l'attestor est REFUSÉ à l'admission (et audité).
    # Validé en DRYRUN d'abord ; la révision prod courante tourne déjà sur une image attestée.
    enforcement_mode = "ENFORCED_BLOCK_AND_AUDIT_LOG"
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

  # Le SA d'apply a besoin de notes.setIamPolicy (containeranalysis.admin) pour ce binding.
  depends_on = [google_project_iam_member.bootstrap_binauthz]
}

resource "google_project_iam_member" "build_attestor_viewer" {
  project = var.project_id
  role    = "roles/binaryauthorization.attestorsViewer"
  member  = "serviceAccount:${var.deployer_sa_email}"
}

# Créer l'occurrence d'attestation : sign-and-create appelle containeranalysis.occurrences.create
# au niveau projet (notes.attacher seul, sur la note, ne suffit pas).
resource "google_project_iam_member" "build_occurrences_editor" {
  project = var.project_id
  role    = "roles/containeranalysis.occurrences.editor"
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
