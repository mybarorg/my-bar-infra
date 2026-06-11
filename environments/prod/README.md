# Production Prerequisites

This stack now enforces part of the production readiness checks directly in Terraform, but some prerequisites still live outside Terraform.

Before running `terraform apply` in `environments/prod`:

- Ensure both Artifact Registry images exist:
  - Terraform only needs bootstrap image references so the services can be created initially.
  - Day-to-day image rollouts are expected to be handled by the frontend/backend application CI pipelines.
  - The Terraform modules ignore later image changes on Cloud Run so infra applies do not overwrite application deployments.
- Ensure DNS `A` records for `my-bar.fr` and `api.my-bar.fr` point to the frontend and backend load balancer IPs after creation.
  - The LB IPs are exposed as Terraform outputs: `frontend_lb_ip_address` and `api_lb_ip_address`.

## Externally-managed secrets

Some secret **values** are intentionally kept out of Terraform (never in state, never in `tfvars`).
Terraform only creates the Secret Manager *container* and grants the backend access to it; the
*version* (the actual value) is added out-of-band.

- **`mail-password-prod`** — the SMTP/Gmail app password. Terraform creates the secret container
  but **no version**. The backend reads it via `key = "latest"`, so a version **must exist before
  the backend is deployed**, otherwise the Cloud Run revision fails to start.

  Add the value once (and on each rotation) with:

  ```bash
  printf '%s' 'THE_GMAIL_APP_PASSWORD' \
    | gcloud secrets versions add mail-password-prod \
        --project=mybar-472412 --data-file=-
  ```

  Verify a version exists:

  ```bash
  gcloud secrets versions list mail-password-prod --project=mybar-472412
  ```
