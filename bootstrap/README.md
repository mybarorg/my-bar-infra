# Terraform Backend Bootstrap

This stack creates the shared GCS bucket used by the root Terraform backend.

## 1) Configure variables

```bash
cd bootstrap
cp terraform.tfvars.example terraform.tfvars
```

Edit `terraform.tfvars` if needed.

## 2) Create/Update the backend bucket

```bash
terraform init
terraform apply
```

Expected bucket name:
- `${project_id}-terraform-state`

## 3) Reconfigure root backend

From repository root:

```bash
terraform init -reconfigure
```

The root backend is configured with:
- bucket: `mybar-472412-terraform-state`
- prefix: `my-bar-infra`

## 4) Verify workspaces and state paths

```bash
terraform workspace list
terraform workspace select dev
terraform state list
terraform workspace select prod
terraform state list
```
