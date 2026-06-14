# Plan de mise en production — MyBar Infra

> Document de planification du **premier déploiement de l'environnement `environments/prod`**.
> Établi le 2026-06-14 à partir d'une review du code (`environments/prod`, `bootstrap`, modules, workflows CI).
> Règle structurante : **tout `terraform apply` passe par la CI** (workflows `terraform-plan-dispatch.yml` → `terraform-apply.yml`). Aucun apply local.

---

## 1. Synthèse de la review

### 1.1 Architecture cible (prod)

| Domaine | Ressource | Notes |
|---|---|---|
| Réseau | VPC dédié `my-bar-prod-private` + subnet `…-ew1` (`10.20.0.0/26`), PSA `10.20.128.0/20`, peering servicenetworking | Direct VPC egress, pas de connecteur Serverless |
| Données | Cloud SQL PG **IP privée**, `db-custom-2-7680`, **ZONAL**, `ENCRYPTED_ONLY`, deletion_protection, backups + PITR | Connexion app en TCP+TLS `require`, plus de socket Cloud SQL |
| Cache | Memorystore Redis `STANDARD_HA`, 1 GiB, AUTH + TLS, `prevent_destroy` | |
| Calcul | Cloud Run v2 backend (NestJS) + frontend (React), `min=0` (scale-to-zero) | SA runtime dédiés par service |
| Exposition | LB frontend (CDN) + LB API (IAP/Cloud Armor, `/admin` restreint au CIDR VPN) | Certs managés `my-bar.fr` / `api.my-bar.fr` |
| Secrets | 8 secrets gérés par TF (DB, Redis, JWT×4, admin×2) + `mail-password-prod` (valeur hors TF) | |
| Observabilité | 2 uptime checks, ~10 alertes seuil, dashboard "Production Overview" | 2 notification channels référencés |
| IAM | SA runtime backend/frontend, `actAs` scopés pour le déployeur et l'apply SA | |

### 1.2 Points forts

- **Parité plan/apply** garantie par le dispatch en 2 temps (apply d'un `tfplan` relu, garde anti-`stale`).
- Séparation des SA propre : `ci-terraform-prod` (apply), `github-actions-deployer-prod` (déploiements applicatifs), SA runtime sans rôle pour le frontend.
- Sécurité réseau cohérente : DB/Redis en IP privée, backend en ingress `internal-and-cloud-load-balancing`, Cloud Armor + restriction `/admin` au VPN.
- Garde-fous TF : validations sur tier DB / SMTP, `deletion_protection` DB, `prevent_destroy` Redis, `ignore_changes` sur l'image Cloud Run (l'infra ne réécrit pas les déploiements applicatifs).
- Secret mail jamais dans le state/tfvars.

### 1.3 Constats / risques (à traiter avant ou pendant)

| # | Sévérité | Constat | Action |
|---|---|---|---|
| R1 | 🔴 Bloquant | Le runbook `DEPLOYMENT.md` casse 2 dépendances circulaires via `terraform apply -target` **en local**, incompatible avec la CI (`apply tfplan`, **pas de `-target`**) et avec la règle CI-only. | **Décision retenue : déplacer l'amorçage dans `bootstrap`** (cf. §2 et §3). |
| R2 | 🟠 Élevé | Course IAM au 1er apply : `ci-terraform-prod` doit avoir `serviceAccountUser`/`actAs` sur les SA runtime **avant** la création des services Cloud Run. Les bindings `apply_act_as_*` sont créés dans le **même** apply, sans dépendance explicite → la création du service peut précéder le binding (et propagation IAM différée). | Ajouter ces bindings au `depends_on` des modules Cloud Run (§3.3). À défaut, re-lancer l'apply (idempotent). |
| R3 | 🟡 Moyen | 2 notification channels (IDs en dur dans `terraform.tfvars`) référencés par ~10 alertes. Un ID invalide/supprimé **fait échouer l'apply**. | Vérifier leur existence avant le plan (§4). |
| R4 | 🟡 Moyen | `api_uptime_path = /health` doit rester **public** (pas de guard JWT, hors `/admin`) et renvoyer 2xx, sinon l'alerte uptime API reste rouge. | Confirmer côté backend avant go-live. |
| R5 | 🔵 Info | Incohérence de posture coût : DB **ZONAL** (HA retirée) mais Redis **STANDARD_HA**. `min=0` + uptime checks toutes les 60 s → les services ne descendent jamais vraiment à zéro (coût ≈ 1 instance chaude). | Choix assumés ; à arbitrer post-lancement. |
| R6 | 🔵 Info | `waf_preview = true` : OWASP en preview (non bloquant) au lancement. | Basculer à `false` après lecture des logs (§8). |

### 1.4 Hypothèse d'état

Ce plan suppose le **state prod vierge** (premier déploiement). L'étape de revue de plan (§5, étape 3) **confirme** ce point : tout doit apparaître en `create`. Si des ressources pré-existent (DB publique, security policies…), traiter les `update in place` / `replace` signalés avant d'appliquer (cf. « Points de vigilance » du `DEPLOYMENT.md`).

---

## 2. Stratégie d'amorçage retenue

Pour qu'un **unique apply prod via CI** réussisse, on supprime les deux dépendances circulaires en déplaçant leurs ressources « socle » dans le stack **`bootstrap`** (lui aussi appliqué via CI, *avant* prod) :

1. **Dépôt Artifact Registry backend** — aujourd'hui créé par env dans le module `cloudrun-nest`, donc dans le même apply que le service qui consomme l'image. → remplacé par un **dépôt partagé `my-bar-backend`** dans `bootstrap` (« build once, deploy everywhere », dev + prod), pour pouvoir **pousser l'image avant** l'apply.
2. **Conteneur de secret `mail-password-prod`** — aujourd'hui créé dans `environments/prod/secrets.tf`, mais le backend (même apply) lit sa version `latest`. → **sorti de Terraform** : conteneur + valeur créés via `gcloud` avant l'apply prod (le SA bootstrap n'a aucun droit Secret Manager). Prod le référence par son `secret_id` littéral.

Le dépôt frontend (`my-bar-frontend`, partagé) est **déjà** dans `bootstrap` — rien à faire.

Résultat : `bootstrap apply` → push des 2 images + version mail → **un seul `prod apply` propre**, 100 % CI.

---

## 3. Changements de code préparatoires (PR à merger avant déploiement)

> À livrer en une PR (ou deux : amorçage R1 puis fix R2), reviewée et mergée sur `main` **avant** de lancer le plan prod.

### 3.1 Dépôt AR backend → `bootstrap` (R1)

- **Module `modules/cloudrun-nest`** : rendre la création du dépôt conditionnelle pour ne pas casser `dev`.
  - Ajouter une variable `manage_artifact_registry` (bool, **default `true`**).
  - Passer `google_artifact_registry_repository.nest_repo` en `count = var.manage_artifact_registry ? 1 : 0`.
- **`bootstrap/main.tf`** : ajouter un dépôt partagé `google_artifact_registry_repository` `repository_id = "my-bar-backend"`, format `DOCKER`, région `europe-west1` (sur le modèle de `frontend_repo`) + un output.
- **`environments/prod/main.tf`** et **`environments/dev/main.tf`** : passer `manage_artifact_registry = false` au module `cloudrun_backend`.
- **`backend_image_name`** (tfvars dev + prod) → `…/my-bar-backend/my-bar-backend:latest`.
- Les anciens dépôts par env (`my-bar-backend-dev`, `my-bar-backend-prod`) disparaissent. ⚠️ **Migration dev** : `my-bar-backend-dev` contient l'image dev **en cours d'exécution** → pousser l'image dans `my-bar-backend` **et redéployer le backend dev** (CI) AVANT l'apply dev qui détruit `my-bar-backend-dev` (sinon échec de pull au prochain cold start). Prod : pas d'image dans l'ancien dépôt, suppression sans risque.

### 3.2 Conteneur secret mail → hors Terraform (R1)

- **`environments/prod/secrets.tf`** :
  - Supprimer la ressource `google_secret_manager_secret.mail_password`.
  - La remplacer par un `secret_id` littéral (`local.mail_password_secret_id = "mail-password-prod"`) ; ajuster `local.backend_secret_ids.mail_password` et le binding `secretmanager.secretAccessor` (qui reste en prod, pour le SA runtime backend).
- **`environments/prod/main.tf`** : `mail_password_secret_name` → le local littéral.
- **Pas de gestion dans `bootstrap`** : le SA bootstrap n'a aucun droit Secret Manager (et on évite d'élargir le stack le plus privilégié). Le **conteneur ET la valeur** sont créés via `gcloud` (§5, étape 4).

> Référence par chaîne littérale (et non data source) : le `plan` prod ne dépend pas de l'existence du secret ; il n'est requis qu'à l'**apply**.

### 3.3 Fix course IAM actAs (R2)

Ajouter au `depends_on` des appels de module `cloudrun_backend` **et** `cloudrun_react` (dans `environments/prod/main.tf`) les bindings d'`actAs` de l'apply SA correspondants :

```hcl
# module.cloudrun_backend → depends_on += [
#   google_service_account_iam_member.apply_act_as_backend_runtime,
#   google_service_account_iam_member.deployer_act_as_backend_runtime,
# ]
# module.cloudrun_react → depends_on += [
#   google_service_account_iam_member.apply_act_as_frontend_runtime,
#   google_service_account_iam_member.deployer_act_as_frontend_runtime,
# ]
```

> Mitigation de secours si la course survient malgré tout : re-lancer le plan + apply prod (l'opération est idempotente, les bindings seront alors en place).

### 3.4 Mise à jour de la doc

- Réécrire `environments/prod/DEPLOYMENT.md` (suppression des `apply -target` locaux) pour refléter le flux CI-only décrit ici, ou y renvoyer vers ce document.

---

## 4. Pré-requis hors Terraform (à vérifier avant le plan)

- [ ] **Bootstrap déjà appliqué** au moins une fois (bucket de state GCS, WIF, SA, KMS, dépôts AR partagés).
- [ ] Variables de dépôt GitHub présentes : `WIF_PROVIDER`, `WIF_SA_PLAN`, `WIF_SA_TERRAFORM_BOOTSTRAP`, `WIF_SA_TERRAFORM_PROD` (et déploiement applicatif : `secrets.GCP_CREDENTIALS` / WIF deployer).
- [ ] **Environnement GitHub `production`** configuré (le sujet OIDC `environment:production` conditionne l'impersonation de `ci-terraform-prod` et du deployer prod).
- [ ] Les **2 notification channels** (`8476921069726084385`, `14724270028576859973`) existent dans `mybar-472412` — **R3**.
      `gcloud beta monitoring channels list --project=mybar-472412`
- [ ] Route **`/health` backend publique** et 2xx, hors `/admin` — **R4**.
- [ ] Accès **DNS** au domaine `my-bar.fr` (création des A records après l'apply).
- [ ] Identité OAuth Google (`google_client_id`) et compte SMTP Gmail (App Password) prêts.

---

## 5. Séquence de déploiement (CI-only)

### Étape 0 — Merge des changements §3
PR §3 reviewée et mergée sur `main`. Le plan/apply travaillent sur ce commit.

### Étape 1 — Apply `bootstrap` (CI)
1. **Terraform Plan (dispatch)** → `environment = bootstrap`. Relire le Job Summary, noter le `run_id`.
2. **Terraform Apply** → `environment = bootstrap`, `plan_run_id = <run_id>`.
3. Vérifie la création du dépôt AR backend partagé `my-bar-backend`.

### Étape 2 — Pousser les images applicatives
Déclencher les CI applicatives **backend** et **frontend** (env GitHub `production`) pour builder/pousser `:latest` vers :
- backend (partagé) : `europe-west1-docker.pkg.dev/mybar-472412/my-bar-backend/my-bar-backend:latest`
- frontend (partagé) : `europe-west1-docker.pkg.dev/mybar-472412/my-bar-frontend/my-bar-frontend:latest`

Vérifier la présence des tags :
```bash
gcloud artifacts docker images list europe-west1-docker.pkg.dev/mybar-472412/my-bar-backend --include-tags --project=mybar-472412
gcloud artifacts docker images list europe-west1-docker.pkg.dev/mybar-472412/my-bar-frontend     --include-tags --project=mybar-472412
```

### Étape 3 — Plan prod (CI) + revue humaine
1. **Terraform Plan (dispatch)** → `environment = prod`.
2. **Relire le plan** (Job Summary). **Confirmer R1.4** : tout en `create`, aucun `destroy`/`replace` inattendu (vérifier en particulier qu'aucune `google_compute_security_policy` n'est recréée). Noter le `run_id`.

### Étape 4 — Créer le conteneur + la valeur du secret mail (gcloud)
```bash
# Conteneur + 1ʳᵉ version en un appel (le conteneur n'est pas géré par Terraform)
printf '%s' 'LE_GMAIL_APP_PASSWORD' \
  | gcloud secrets create mail-password-prod \
      --replication-policy=automatic --data-file=- --project=mybar-472412
gcloud secrets versions list mail-password-prod --project=mybar-472412   # ≥1 version attendue
```
> ⚠️ À faire **avant** l'apply (le backend lit `latest` à la création de sa révision). Si le state a bougé depuis l'étape 3, **re-planifier** (nouveau `run_id`) avant l'apply (garde anti-`stale`).

### Étape 5 — Apply prod (CI)
**Terraform Apply** → `environment = prod`, `plan_run_id = <run_id de l'étape 3>`.
Crée réseau, Cloud SQL privé (~10-15 min), Redis, secrets+versions, Cloud Run, LB, IAM, observabilité.

### Étape 6 — DNS & certificats
```bash
# Récupérer les IP via les outputs du run d'apply (ou un plan prod ultérieur)
#   frontend_lb_ip_address → A record  my-bar.fr
#   api_lb_ip_address      → A record  api.my-bar.fr
```
Créer les A records puis attendre le passage des certificats managés en `ACTIVE` (jusqu'à ~60 min).

---

## 6. Validation post-déploiement

- [ ] `https://my-bar.fr` répond (CDN actif).
- [ ] `https://api.my-bar.fr` répond ; `http://` → 301.
- [ ] Backend ↔ Cloud SQL OK dans les logs Cloud Run (IP privée TCP 5432 + TLS `require` ; pas d'erreur `requires SSL` / `self signed certificate` → sinon vérifier `DATABASE_SSL_ENABLED=true`).
- [ ] Backend ↔ Redis OK (AUTH + TLS).
- [ ] Emails fonctionnels (secret mail résolu).
- [ ] `/admin` bloqué hors VPN, accessible depuis le CIDR `35.210.225.204/32`.
- [ ] Les 2 uptime checks au **vert**, dashboard *My Bar — Production Overview* alimenté, aucune alerte en échec permanent.
- [ ] Logs Cloud Armor : surveiller `previewAction` des règles OWASP.

---

## 7. Durcissement post-lancement (non bloquant)

- Basculer `waf_preview = false` après observation des logs OWASP, puis re-plan/apply (**R6**).
- Alertes de **budget** GCP.
- Probes Cloud Run `startup`/`liveness`.
- Rotation des secrets app (JWT/refresh/admin ; DB via `db_password_rotation_version`).
- Arbitrer **R5** : HA Redis vs ZONAL DB, `min_instances` selon le coût/latence visé.
- Tuning Cloud SQL (`database_flags`, rétention) & Redis (`maxmemory-policy`).

---

## 8. Rollback & points de vigilance

- **Apply partiel en échec** : l'apply n'est pas transactionnel. En cas d'erreur, lire le message, corriger la cause (image manquante, version mail, channel invalide, course IAM R2) puis **re-plan + re-apply** (idempotent).
- **`deletion_protection` (DB) / `prevent_destroy` (Redis)** : un `destroy` est volontairement bloqué — ne pas contourner sans décision explicite.
- **Cloud SQL public→privé / REGIONAL→ZONAL** : si l'instance pré-existe, ce sont des updates in-place (bref redémarrage / perte HA). Vérifier au plan.
- **Cloud Armor en sous-module** : des `moved` blocks préservent l'état ; vérifier au plan qu'aucune policy n'est détruite/recréée.

---

## 9. Checklist récapitulative

```
[ ] §3  PR changements (AR backend + secret mail → bootstrap ; fix actAs ; doc) mergée
[ ] §4  Pré-requis hors-TF vérifiés (channels, /health, DNS, GitHub env production)
[ ] 1   bootstrap : plan → apply (CI)
[ ] 2   Images backend + frontend poussées (:latest)
[ ] 3   prod : plan (CI) + revue (tout en create)
[ ] 4   Version mail-password-prod ajoutée (gcloud)
[ ] 5   prod : apply (CI)
[ ] 6   A records DNS + certificats ACTIVE
[ ] 7   Validation post-déploiement (§6)
[ ] 8   Durcissement planifié (waf_preview=false, budgets, probes…)
```
