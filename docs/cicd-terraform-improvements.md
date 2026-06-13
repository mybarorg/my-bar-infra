# Plan d'amélioration CI/CD Terraform

> Document de planification + suivi. Objectif : pipelines Terraform state-of-the-art
> et least privilege des service accounts.
>
> **Statut global : 🟢 chantiers majeurs terminés** (least-privilege + parité +
> migration Cloud Run v2). Reste des améliorations 🟡 de qualité/supply-chain.
>
> Légende sévérité : 🔴 critique · 🟠 important · 🟡 amélioration
> Légende statut : `[ ]` à faire · `[~]` en cours · `[x]` fait · `[-]` écarté

---

## 0. Contexte

Repos (org GitHub `mybarorg`) : `my-bar-infra` (ce repo, Terraform), `my-bar-frontend`,
`my-bar-backend` (chacun sa CI build & deploy Cloud Run).

State : bucket GCS `mybar-472412-terraform-state` (préfixes `*-bootstrap|dev|prod`),
CMEK + versioning + UBLA. Auth : Workload Identity Federation (OIDC, sans clé).

### Service accounts — état final
| SA | Rôles | `editor` |
|---|---|---|
| `ci-tf-plan` | `viewer` + rôle custom `tfPlanIamReader` (les `*.getIamPolicy`) + `objectViewer` state | non |
| `ci-terraform-dev` | `terraform_env_sa_roles` (granulaires) | non |
| `ci-terraform-prod` | `terraform_env_sa_roles` (granulaires) | non |
| `ci-terraform-bootstrap` | `terraform_bootstrap_sa_roles` (WIF/IAM/state/KMS/AR) | non |
| `github-actions-deployer(-prod)` | `run.admin` + `iam.serviceAccountUser` + `artifactregistry.writer` | non |

---

## 1. Least privilege des service accounts — ✅ FAIT

### 1.1 🔴 SA read-only dédié pour le `plan` — [x]
Un seul SA partagé `ci-tf-plan` (read-only), impersonné par tout run du repo (`principalSet`).
- [x] SA `ci-tf-plan` + WIF + `roles/viewer` + `objectViewer` sur le bucket de state
- [x] `terraform-plan.yml` + dispatch basculés dessus, `-lock=false` en plan
- [x] **Rôle custom `tfPlanIamReader`** (géré hors-TF, référencé en binding) : `viewer`
      ne couvre pas `storage.buckets.getIamPolicy` & co, nécessaires au refresh des
      ressources `*_iam_member`. Read-only.

### 1.2 🟠 Remplacer `roles/editor` par des rôles granulaires — [x]
- [x] Audit des ressources dev/prod → variable `terraform_env_sa_roles` (superset aligné)
- [x] `editor` retiré de prod (via la variable) et de dev (retrait manuel `gcloud`,
      car attribué hors-Terraform)

### 1.3 🟠 SA dédié au bootstrap — [x]
- [x] `ci-terraform-bootstrap` + `terraform_bootstrap_sa_roles` + WIF `environment:bootstrap`
- [x] Job `apply-bootstrap` basculé dessus (variable `WIF_SA_TERRAFORM_BOOTSTRAP`)
- [x] Rôles bootstrap devenus inutiles retirés de `ci-terraform-dev` (pool admin, KMS/bucket)

### 1.4 🟡 Cadrer `iam.serviceAccountUser` — [ ]
- [ ] Restreindre l'`actAs` au niveau des SA runtime ciblés (raffinement restant)

---

## 2. Parité plan → apply — ✅ FAIT

### 2.1 🔴 Sauvegarder et appliquer le plan exact — [x]
Dispatch en **2 temps** (privé Free : pas de required reviewers natifs) : un dispatch
_plan_ uploade `tfplan` en artifact + affiche son `run_id` ; un dispatch _apply_
télécharge l'artifact de ce `run_id` et fait `terraform apply tfplan`.
- [x] Workflow réutilisable `terraform-env.yml` (mode plan | apply)
- [x] `terraform-plan-dispatch.yml` (étape 1) + `terraform-apply.yml` réécrit (étape 2)
- [-] ~~Re-plan + comparaison~~ : remplacé par la détection **native** « saved plan is
      stale » de Terraform (échoue si le state a bougé).

### 2.2 🟠 `-detailed-exitcode` sur le plan — [x]
- [x] Présent pour l'**affichage du statut** (✅/📝/⚠️).
- [-] ~~Skip de l'apply si no-op~~ : retiré — le wrapper `setup-terraform` masquait
      l'exit code 2 → apply skippé à tort. L'apply applique **toujours** le `tfplan`
      (no-op inoffensif). Wrapper désactivé (`terraform_wrapper: false`).

---

## 3. Workflow Plan (PR) — autres correctifs

- [~] 🟠 **Commentaire PR « sticky »** (upsert par marqueur) — *en cours (ce lot)*
- [~] 🟠 **Migrer `tfsec` → Trivy** (`aquasecurity/trivy-action`, gate bloquant) — *en cours*
- [~] 🟡 **Lockfiles providers** committés + `-lockfile=readonly` — *en cours*
- [ ] 🟡 **TFLint** (règles google) + **pre-commit**
- [ ] 🟡 **Épingler les actions au SHA** + Dependabot
- [ ] 🟡 **Découper les permissions** : job `plan` (id-token) / job `comment` (pull-requests write)

---

## 4. Workflow Apply (dispatch) — autres correctifs

- [x] 🔴 **Supprimer l'apply en aveugle** → dispatch 2 temps (plan relu puis apply du plan exact)
- [-] 🟠 ~~Protections d'environnement (required reviewers)~~ → **caduc** : indispo sur repo
      privé GitHub **Free** (org). Le gate humain = la relecture entre les 2 dispatches.
- [-] 🟠 ~~Apply sur merge (GitOps)~~ → **écarté** : modèle dispatch manuel assumé.
- [ ] 🟡 **Notifications + outputs post-apply** (Slack / commentaire)

---

## 5. Briques « state of the art »

- [ ] 🟡 **Infracost** : estimation de coût en commentaire PR
- [ ] 🟡 **Supply chain** : lockfile `readonly` (en cours §3) + actions par SHA + Dependabot

---

## 6. Migration Cloud Run v1 → v2 — ✅ FAIT (non planifié initialement)

Surgi lors de la vérif dev : conflit entre l'infra Terraform et les CI applicatives qui
déploient les services Cloud Run, + bug v1 (`ingress` en annotation de révision, 409 sur
révisions). Résolu en migrant vers `google_cloud_run_v2_service` (noms de révision auto).

- [x] **Frontend** (`cloudrun-react`) v2 : la **CI frontend** possède le template
      (image/env/canary/trafic) → `ignore_changes = [template, traffic, client, client_version, scaling]`.
- [x] **Backend** (`cloudrun-nest`) v2 : l'**infra** possède la config (env/secrets/cloudsql/
      ingress), la **CI backend** ne pousse que l'image →
      `ignore_changes = [image, annotations, labels, client, client_version, scaling]`.
- [x] `deletion_protection` paramétrable (false en dev).
- Migration en `delete` manuel + recreate (downtime dev toléré) à cause du même nom de service.

---

## 7. Correctifs non planifiés (incidents résolus)

- [x] **SA de plan / `getIamPolicy`** : `viewer` ne suffit pas pour rafraîchir les
      `*_iam_member` → rôle custom read-only `tfPlanIamReader`.
- [x] **Apply skippé à tort** : wrapper `setup-terraform` masquant l'exit code de
      `-detailed-exitcode` → `terraform_wrapper: false` + apply inconditionnel du `tfplan`.

---

## 8. Reste à faire (priorisé)

| # | Item | Sévérité | Statut |
|---|---|---|---|
| 1 | Lockfiles + `-lockfile=readonly` (§3) | 🟡 | ✅ fait |
| 2 | tfsec → Trivy (§3) | 🟠 | ✅ fait |
| 3 | Commentaire PR sticky (§3) | 🟠 | ✅ fait |
| 4 | SHA-pin actions + Dependabot (§3) | 🟡 | ✅ fait |
| 5 | TFLint + pre-commit (§3) | 🟡 | ✅ fait |
| 6 | Infracost (§5) | 🟡 | ⏸️ différé |
| 7 | Notifications post-apply (§4) | 🟡 | ✅ fait |
| 8 | Cadrer `actAs` / serviceAccountUser (§1.4) | 🟡 | dev ✅ / prod 🟡 (code fait, apply requis) |
| 9 | Réconcilier rôles SA reality↔code (cf. Notes) | 🟡 | ✅ fait |

> Contrainte projet : **apply uniquement via la CI** (jamais en local — backend GCS
> partagé, le drift casserait les plans de PR).

---

## Notes / arbitrages

- Repos privés en plan **GitHub Free** → pas de protection rules d'Environments
  (required reviewers/wait timer) ; d'où le dispatch manuel en 2 temps.
- Partage de responsabilités Cloud Run : **front** = CI possède le déploiement ;
  **back** = infra possède la config, CI pousse l'image.

### Nettoyages SA restants (reality vs code) — dernière mise à jour 2026-06-13

État §1.4 :
- **dev** ✅ : plus aucun `serviceAccountUser` projet (`ci-terraform-dev` retiré ;
  `github-actions-deployer` ne l'avait pas). Tout passe par les `actAs` scopés
  (`backend_runtime` / `frontend_runtime`).
- **prod** 🟡 : `serviceAccountUser` retiré de `deployer_prod_sa_roles` dans le code
  (`bootstrap/variables.tf` — M1). Le prochain `terraform apply` bootstrap retirera
  le rôle de `github-actions-deployer-prod`. `ci-terraform-prod` n'a jamais eu
  `serviceAccountUser` (confirmé par dump IAM).

Over-grants **hors-code** → tous retirés le 2026-06-13 (objectif `terraform_env_sa_roles` == réalité atteint) :
- `ci-terraform-dev` :
  - ~~`roles/artifactregistry.admin`~~ (résidu partage bootstrap) ✅ retiré
  - ~~`roles/iam.securityAdmin`~~ ✅ retiré
  - ~~`roles/monitoring.editor`~~ (redondant avec `monitoring.admin`) ✅ retiré
  - ~~`roles/logging.logWriter`~~ ✅ retiré
- `github-actions-deployer` (dev) :
  - ~~`roles/runtimeconfig.admin`~~ ✅ retiré
  - ~~`roles/storage.objectUser`~~ ✅ retiré
- **SA compute par défaut** (`…-compute@developer.gserviceaccount.com`) : `roles/editor`
  **déjà retiré** — aucun rôle projet. ✅
- **Prod runtime SAs** (`my-bar-backend-prod`, `my-bar-frontend-prod`) : n'existent pas
  encore (environnement prod non appliqué).
- Comptes humains en `roles/owner` / `editor` : hors périmètre CI/CD, mais à auditer.
