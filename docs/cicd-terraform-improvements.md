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

---

## 9. Migration CI/CD → Digger (OpenTaco) — flux par commentaire de PR

Refonte du parcours plan/apply pour supprimer la friction du dispatch en 2 temps
(re-plan manuel, choix d'env, copie du `run_id`). Adoption de **Digger** (OSS, MIT,
rebrandé OpenTaco le 2025-11-07) en **mode backendless** (aucun orchestrateur).

**Flux cible** : PR → plan auto (commentaire) → **approbation de PR** (le gate) →
commentaire `digger apply` → apply du plan → merge. Plus de `run_id`, plus de choix
d'env manuel, plus de `dorny/paths-filter` (détection native via `digger.yml`).

### Décisions
- **Gate sur GitHub Free** : `apply_requirements: [approved]` (cf.
  `libs/apply_requirements/apply_requirements.go` → `GetApprovals` via l'API GitHub),
  **indépendant** de la branch protection (indispo en privé Free). + `undiverged`
  (remplace la détection "stale plan"). Le gate humain = l'approbation de PR.
- **Séparation des SA préservée** par événement : `pull_request` (plan auto sur code
  non relu) → `WIF_SA_PLAN` read-only ; `issue_comment` (`digger apply`) → SA write.
  Concession : un `digger plan` *en commentaire* utilise le SA write.
- **SA write unique** (`WIF_SA_TERRAFORM_DEV`, repo-wide) pour dev **et** prod : même
  projet GCP, rôles identiques (`terraform_env_sa_roles`). Digger ne gère qu'un SA par
  job en GCP (les rôles par-projet ne sont natifs qu'en AWS). Conséquence assumée :
  l'apply prod n'utilise plus le SA scopé `environment:prod` ; la protection prod
  repose sur l'approbation obligatoire. **`wif.tf` inchangé.**
- **bootstrap hors Digger** : exige le SA privilégié `ci-terraform-bootstrap` (rôles
  WIF/KMS/IAM absents du SA d'apply) → reste sur le dispatch dédié
  (`terraform-plan-dispatch.yml` / `terraform-apply.yml` / `terraform-env.yml`).

### Fichiers
- `digger.yml` (racine) : projets `dev`/`prod`, `include_patterns: ["../../modules/**"]`,
  `apply_requirements: [approved, undiverged]`, init `-lockfile=readonly`.
- `.github/workflows/digger.yml` : backendless (`GITHUB_CONTEXT`, `LOCK_PROVIDER: gcp`,
  bucket `mybar-472412-digger`), SA résolu par `github.event_name`, `diggerhq/digger@v0.6.146`.
- `.github/workflows/tf-checks.yml` : gate statique bloquant (fmt + validate + Trivy),
  **sans auth GCP** (remplace les étapes statiques de l'ex-`terraform-plan.yml`).
- `bootstrap/digger.tf` : bucket GCS dédié (CMEK state, lifecycle 7j) + `objectAdmin`
  pour `ci-tf-plan` (le SA write a déjà `storage.admin` projet).
- **Supprimé** : `.github/workflows/terraform-plan.yml` (plan dev/prod repris par Digger).

### Transition (respecte « apply uniquement via la CI »)
1. [x] Merger la PR de migration (CI legacy en place jusqu'au merge).
2. [x] Appliquer **bootstrap** via le dispatch → bucket `mybar-472412-digger` + IAM créés.
3. [ ] Valider Digger de bout en bout sur une PR dev (plan → approbation → `digger apply`)
   — cf. § 10 « Tests ».

> **GitHub Free privé : pas de branch protection / rulesets** (fonctionnalité Team).
> Le gate ne s'appuie donc PAS dessus : `apply_requirements: [approved]` est vérifié
> par Digger via l'API GitHub (`GetApprovals`) → pas d'apply sans approbation, même
> sans branch protection. Limites assumées sur Free : on ne peut pas bloquer le *merge*
> d'une PR non approuvée (sans effet : merge ≠ apply, `apply_after_merge` reste false),
> ni rendre `tf-checks`/Trivy *bloquant* (il reste consultatif — l'approbateur tranche).
> Pour rendre Trivy réellement bloquant sur Free : le déplacer en step du workflow de
> plan Digger (un HIGH fait échouer le plan → rien à appliquer).

### Reste / hors scope
- OpenTofu (Digger compatible), drift detection (`schedule:` → `digger plan`), Infracost.
- Trimmer les inputs `dev`/`prod` des workflows de dispatch (désormais bootstrap-only).

---

## 10. Fonctionnement courant & tests

### Flux

```
PR ouverte / push sur PR
  ├─ tf-checks.yml        : fmt + validate + Trivy (sans auth GCP, consultatif)
  └─ digger.yml (plan)    : auth WIF_SA_PLAN (read-only) → plan dev/prod → commentaire
        │
        ▼ un humain relit le plan et APPROUVE la PR
        │
  commentaire `digger apply`
  └─ digger.yml (apply)   : auth WIF_SA_TERRAFORM_DEV (write)
                            gate apply_requirements [approved, undiverged]
                            → apply → merge

bootstrap : HORS Digger → terraform-plan-dispatch.yml + terraform-apply.yml (SA bootstrap)
```

| Workflow | Déclencheur | SA | Rôle |
|---|---|---|---|
| `tf-checks.yml` | PR (paths tf) | aucun | fmt + validate + Trivy (consultatif) |
| `digger.yml` (plan) | `pull_request` | `WIF_SA_PLAN` (read-only) | plan auto dev/prod → commentaire |
| `digger.yml` (apply) | commentaire `digger apply` | `WIF_SA_TERRAFORM_DEV` (write) | apply après approbation |
| `terraform-*dispatch/apply` | manuel | `WIF_SA_TERRAFORM_BOOTSTRAP` | bootstrap uniquement |

### Tests

1. **Plan auto + séparation read-only** : PR modifiant `environments/dev/` → Digger poste
   un plan `dev`. Logs du run *Digger* → step *Google Auth* : SA = `ci-tf-plan@…`.
2. **Gate d'approbation** : commenter `digger apply` **sans** approbation → refus
   (*« a minimum of one approval is required »*). Approuver (par un autre que l'auteur) →
   re-commenter `digger apply` → s'exécute sous `ci-terraform-dev@…`.
3. **Modules partagés** : PR touchant `modules/**` → Digger planifie **dev ET prod**
   (`include_patterns: ["../../modules/**"]`).
4. **Lock PR-level** : `digger apply` sur 2 PR du même projet en parallèle → la 2e bloquée
   (objet de lock dans `mybar-472412-digger`).
5. **Bootstrap** : `terraform-plan-dispatch.yml` + `terraform-apply.yml` (env `bootstrap`)
   fonctionnent toujours.

### Vigilance au 1er run
- Plan échoue faute de code → ajouter `actions/checkout@v4` en 1er step de `digger.yml`
  (l'action est censée se checkout seule, à confirmer).
- `undiverged` : branche en retard sur `main` → rebase/merge `main` dans la PR avant apply.
- Trivy reste **consultatif** (non bloquant en Free) — l'approbateur tranche.
