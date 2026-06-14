# Production Deployment Runbook

Procédure de déploiement de l'environnement de production MyBar.

> Pré-requis state : le **bootstrap doit être appliqué** (state GCS + WIF/SA/KMS + dépôts AR partagés). Ce runbook couvre le déploiement de `environments/prod`.
>
> **Règle :** tout `terraform apply` passe par la CI (workflows _Terraform Plan (dispatch)_ → _Terraform Apply_). **Aucun apply local, aucun `-target`.**
>
> Pour le plan détaillé, la review du code et les changements préparatoires, voir [`docs/prod-go-live-plan.md`](../../docs/prod-go-live-plan.md).

## Amorçage : pas de dépendance circulaire

Un déploiement « tout en un » échouait historiquement sur deux cycles. Ils sont désormais résolus en **provisionnant les ressources socle dans le `bootstrap`** (appliqué via CI, avant prod) :

1. **Image backend** — le dépôt Artifact Registry **partagé `my-bar-backend`** (« build once, deploy everywhere », dev + prod) est créé par le **bootstrap** (et non plus par le module Cloud Run). L'image `:latest` peut donc être poussée **avant** l'apply prod. Le dépôt frontend (`my-bar-frontend`, même principe) est lui aussi dans le bootstrap.
2. **Secret mail** — le conteneur `mail-password-prod` **n'est pas géré par Terraform** (le SA bootstrap n'a aucun droit Secret Manager) : il est créé une fois via `gcloud`, en même temps que sa **valeur** (Gmail App Password). Prod le référence par son `secret_id` littéral. Conteneur + version doivent exister **avant l'apply prod**.

Résultat : **un seul `prod apply` via CI** suffit, sans apply ciblé ni apply local.

## Pré-requis à vérifier avant de commencer

- [ ] **Bootstrap appliqué** : dépôts AR partagés `my-bar-frontend` / `my-bar-backend` présents.
- [ ] Conteneur de secret `mail-password-prod` créé via `gcloud` (voir Phase 2).
- [ ] SA déployeur `github-actions-deployer-prod@mybar-472412.iam.gserviceaccount.com` et apply SA `ci-terraform-prod@…` existants (créés par le bootstrap).
- [ ] Environnement GitHub `production` configuré (sujet OIDC requis pour impersonner les SA prod) + variables `WIF_PROVIDER`, `WIF_SA_PLAN`, `WIF_SA_TERRAFORM_PROD`.
- [ ] Les 2 notification channels (IDs dans `terraform.tfvars`) existent. **Critique** : ~10 politiques d'alerte les référencent ; un ID invalide **fait échouer l'apply**.
- [x] `api_uptime_path` = `/health` (route publique, 2xx, hors `/admin`). Vérifier qu'elle reste **publique** (pas de guard JWT).
- [ ] Accès DNS au domaine `my-bar.fr` (les certificats managés ne passent `ACTIVE` qu'une fois les A records posés).

> **Changements primordiaux à valider** :
> 1. **DB en IP privée directe** (plus de socket Cloud SQL) — TLS app câblé (`DATABASE_SSL_ENABLED=true`, `DATABASE_REJECT_UNAUTHORIZED=false`, mode `require`) pour l'instance `ENCRYPTED_ONLY`. À confirmer dans les logs au 1er démarrage.
> 2. **DB zonale (plus de HA) + `min_instances=0`** — choix de coût assumés ; cold start sur la 1ʳᵉ requête après inactivité.

---

## Phase 1 — Bootstrap (CI)

Si le bootstrap n'est pas déjà à jour avec les ressources d'amorçage (dépôt AR backend prod) :

1. _Terraform Plan (dispatch)_ → `environment = bootstrap` ; relire le Job Summary, noter le `run_id`.
2. _Terraform Apply_ → `environment = bootstrap`, `plan_run_id = <run_id>`.

## Phase 2 — Pousser les images & ajouter la version du secret mail

```bash
# 1) Déclencher les CI applicatives backend + frontend (env GitHub "production") pour pousser :latest vers
#    backend (partagé) : europe-west1-docker.pkg.dev/mybar-472412/my-bar-backend/my-bar-backend:latest
#    frontend (partagé) : europe-west1-docker.pkg.dev/mybar-472412/my-bar-frontend/my-bar-frontend:latest
gcloud artifacts docker images list europe-west1-docker.pkg.dev/mybar-472412/my-bar-backend --include-tags --project=mybar-472412
gcloud artifacts docker images list europe-west1-docker.pkg.dev/mybar-472412/my-bar-frontend     --include-tags --project=mybar-472412

# 2) Créer le conteneur du secret mail (une seule fois) ET sa valeur (App Password Gmail).
#    Le conteneur n'est pas géré par Terraform ; la valeur n'est jamais dans le state/tfvars.
#    `gcloud secrets create --data-file` crée le conteneur + la 1ʳᵉ version en un appel.
printf '%s' 'LE_GMAIL_APP_PASSWORD' \
  | gcloud secrets create mail-password-prod \
      --replication-policy=automatic --data-file=- --project=mybar-472412
# Rotation ultérieure : gcloud secrets versions add mail-password-prod --data-file=- ...
gcloud secrets versions list mail-password-prod --project=mybar-472412   # vérifier ≥1 version
```

## Phase 3 — Apply prod (CI)

1. _Terraform Plan (dispatch)_ → `environment = prod`.
2. **Relire le plan** (Job Summary) : tout doit apparaître en `create`, aucun `destroy`/`replace` inattendu (vérifier en particulier qu'aucune `google_compute_security_policy` n'est recréée). Noter le `run_id`.
3. _Terraform Apply_ → `environment = prod`, `plan_run_id = <run_id>`.

> Crée le réseau privé, Cloud SQL privé (~10-15 min), Redis, secrets+versions, Cloud Run, les LB, l'observabilité et l'IAM.
> Si le state a bougé entre le plan et l'apply, l'apply échoue (« saved plan is stale ») → re-planifier (nouveau `run_id`).

## Phase 4 — DNS & certificats

```bash
# Récupérer les IP via les outputs du run d'apply (frontend_lb_ip_address / api_lb_ip_address)
```

- Créer les A records : `my-bar.fr` → frontend IP, `api.my-bar.fr` → API IP.
- Attendre que les certificats managés passent `ACTIVE` (jusqu'à ~60 min).

## Phase 5 — Validation post-déploiement

- [ ] `https://my-bar.fr` répond (CDN actif).
- [ ] `https://api.my-bar.fr` répond ; `http://` → 301.
- [ ] Backend ↔ Cloud SQL OK dans les logs (IP privée TCP 5432 via Direct VPC egress + TLS `require`). En cas d'échec : vérifier `DATABASE_SSL_ENABLED=true` et l'absence de `requires SSL` / `self signed certificate`.
- [ ] Backend ↔ Redis OK (AUTH + TLS). Emails fonctionnels (secret mail résolu).
- [ ] `/admin` bloqué hors IP VPN, accessible depuis le VPN.
- [ ] Logs Cloud Armor : surveiller `previewAction` des règles OWASP. Une fois validé, passer `waf_preview = false` et re-plan/apply.
- [ ] Observabilité : les 2 uptime checks au **vert**, dashboard *My Bar — Production Overview* alimenté, aucune alerte en échec permanent.

---

## Points de vigilance

- **Course IAM actAs** : l'apply SA doit avoir `serviceAccountUser` sur les SA runtime avant la création des services Cloud Run. Les `depends_on` des modules Cloud Run le garantissent ; en cas d'échec IAM au 1er apply, re-plan/apply (idempotent).
- **Cloud SQL public→privé / REGIONAL→ZONAL** : si l'instance pré-existe, ce sont des updates in-place (bref redémarrage / perte HA). Vérifier au plan.
- **Connexion DB en IP privée** : `roles/cloudsql.client` et `roles/cloudsql.instanceUser` du SA backend sont **retirés** (inutiles en TCP + mot de passe).
- **Cloud Armor en sous-module** : des `moved` blocks préservent l'état → **pas de recréation** des policies existantes. Vérifier au plan.

## Améliorations non bloquantes (post-lancement)

- Activer l'enforcement WAF (`waf_preview = false`) après observation des logs OWASP.
- Alertes de **budget** GCP.
- Probes Cloud Run `startup`/`liveness`.
- Rotation des secrets app (JWT/refresh/admin).
- Tuning Cloud SQL (`database_flags`, rétention backup) & Redis (`maxmemory-policy`, `maintenance_policy`).
