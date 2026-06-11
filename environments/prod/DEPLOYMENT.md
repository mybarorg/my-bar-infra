# Production Deployment Runbook

Procédure de déploiement de l'environnement de production MyBar.

> Pré-requis state : le bootstrap doit déjà être appliqué (state GCS + bucket/KMS/IAM en place). Ce runbook couvre uniquement le déploiement de `environments/prod`.

## ⚠️ Deux amorçages à respecter

Un `terraform apply` direct **échoue** à cause de deux dépendances circulaires — d'où un déploiement **en deux phases** :

1. **Images Artifact Registry** — le dépôt backend (`nest_repo`) est créé par le `prod apply`, mais les services Cloud Run échouent si l'image `:latest` n'existe pas à leur création. Créer les dépôts → pousser les images → créer les services. Le dépôt frontend (`my-bar-frontend`) est désormais **partagé (build once, deploy everywhere)** et provisionné par le **bootstrap**, pas par le `prod apply`.
2. **Version du secret mail** — le conteneur `mail-password-prod` est créé par le `prod apply`, mais le backend (même apply) référence sa version `latest`. Sans version préalable, la révision Cloud Run ne démarre pas. Créer le conteneur → ajouter la version → créer le backend.

## Pré-requis à vérifier avant de commencer

- [ ] Le SA déployeur `github-actions-deployer@mybar-472412.iam.gserviceaccount.com` existe (référencé en dur).
- [ ] Les 2 notification channels (IDs dans `terraform.tfvars`) existent dans le projet. **Critique** : ~9 politiques d'alerte les référencent ; un ID invalide ou supprimé **fait échouer l'apply**.
- [x] `api_uptime_path` = `/health` (route publique existante renvoyant 2xx). Vérifier qu'elle reste **publique** (pas de guard JWT) et hors `/admin`.
- [ ] Accès DNS au domaine `my-bar.fr` (les certificats managés ne passent `ACTIVE` qu'une fois les A records posés).
- [ ] `secrets.GCP_CREDENTIALS` configuré dans GitHub Actions.

> **Changements primordiaux à valider avant cette prod** (cf. dernières évolutions) :
> 1. **DB en IP privée directe** (plus de socket Cloud SQL) — TLS côté app câblé (`DATABASE_SSL_ENABLED=true`, `DATABASE_REJECT_UNAUTHORIZED=false`, mode `require`) pour l'instance `ENCRYPTED_ONLY`. À confirmer dans les logs au 1er démarrage (Phase 5).
> 2. **Chemin d'uptime de l'API** — réglé sur `/health` ; s'assurer que cette route reste publique et 2xx.
> 3. **DB zonale (plus de HA) + `min_instances=0`** — choix de coût assumés ; cold start sur la 1ʳᵉ requête après inactivité.

---

## Phase 1 — Fondations prod (apply ciblé)

Appliquer d'abord uniquement les APIs, les dépôts d'images et le conteneur du secret mail :

```bash
cd environments/prod
terraform apply \
  -target=google_project_service.required \
  -target=module.cloudrun_backend.google_artifact_registry_repository.nest_repo \
  -target=google_secret_manager_secret.mail_password
```

## Phase 2 — Pousser les images & créer le secret mail

```bash
# 1) Déclencher les CI applicatives backend + frontend pour builder/pousser :latest vers
#    backend : europe-west1-docker.pkg.dev/mybar-472412/my-bar-backend-prod
#    frontend (partagé) : europe-west1-docker.pkg.dev/mybar-472412/my-bar-frontend

# 2) Ajouter le mot de passe Gmail (App Password) — jamais dans le state/tfvars
printf '%s' 'LE_GMAIL_APP_PASSWORD' \
  | gcloud secrets versions add mail-password-prod --project=mybar-472412 --data-file=-

gcloud secrets versions list mail-password-prod --project=mybar-472412   # vérifier 1 version
```

## Phase 3 — Apply complet

Via **GitHub Actions → Terraform Apply → `prod`** (recommandé, conforme à la règle « apply via CI »).
Crée Cloud SQL privé, Redis, les LB, Cloud Run, l'observabilité (uptime checks, alertes, dashboard) et l'IAM.

> Cloud SQL privé : ~10-15 min. Redis : ~quelques min.

## Phase 4 — DNS & certificats

```bash
cd environments/prod && terraform output     # frontend_lb_ip_address / api_lb_ip_address
```

- Créer les A records : `my-bar.fr` → frontend IP, `api.my-bar.fr` → API IP.
- Attendre que les certificats managés passent `ACTIVE` (jusqu'à ~60 min).

## Phase 5 — Validation post-déploiement

- [ ] `https://my-bar.fr` répond (CDN actif).
- [ ] `https://api.my-bar.fr` répond ; `http://` → redirige en 301.
- [ ] Backend ↔ Cloud SQL : connexion DB OK dans les logs Cloud Run (connexion **IP privée TCP 5432 via Direct VPC egress** + **TLS `require`**, plus de socket Cloud SQL). En cas d'échec, vérifier `DATABASE_SSL_ENABLED=true` sur la révision et l'absence d'erreur `requires SSL` / `self signed certificate`.
- [ ] Emails fonctionnels (secret mail résolu).
- [ ] `/admin` bloqué hors IP VPN, accessible depuis le VPN.
- [ ] Logs Cloud Armor : surveiller `previewAction` des règles OWASP. Une fois validé, passer `waf_preview = false` dans `terraform.tfvars` et re-apply.
- [ ] Observabilité : les 2 uptime checks passent au **vert**, le dashboard *My Bar — Production Overview* affiche des données, aucune alerte n'est en échec permanent (vérifier surtout l'uptime API).

---

## Points de vigilance

- **Cloud SQL public→privé** : si l'instance `my-bar-db-instance-prod` existe déjà avec IP publique, le passage en privé est une mise à jour in-place (bref redémarrage possible). Si neuve, créée privée d'emblée.
- **Cloud SQL REGIONAL→ZONAL** : si l'instance existe déjà en HA régionale, le passage en zonal est une mise à jour in-place (perte de la HA inter-zone, choix de coût assumé).
- **Connexion DB en IP privée** : les rôles IAM `roles/cloudsql.client` et `roles/cloudsql.instanceUser` du SA backend ont été **retirés** (inutiles en TCP + mot de passe). S'ils existaient déjà, l'apply les supprimera.
- **Cloud Armor en sous-module** : les politiques sont passées dans `modules/cloud-armor` ; des `moved` blocks préservent l'état → **pas de recréation** des policies existantes (dev compris). Vérifier au `plan` qu'aucune `google_compute_security_policy` n'est détruite/recréée.

## Améliorations non bloquantes (post-lancement)

- Activer l'enforcement WAF (`waf_preview = false`) après observation des logs OWASP.
- Alertes de **budget** GCP (non couvertes par l'observabilité applicative).
- Probes Cloud Run `startup`/`liveness`.
- Rotation des secrets app (JWT/refresh/admin).
- Tuning Cloud SQL (`database_flags`, rétention backup) & Redis (`maxmemory-policy`, `maintenance_policy`).
