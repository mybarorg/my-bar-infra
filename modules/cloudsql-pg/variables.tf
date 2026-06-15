variable "project_id" {
  type = string
}

variable "region" {
  type = string
}

variable "instance_name" {
  type        = string
  description = "The name of the Cloud SQL instance"
}

variable "tier" {
  type        = string
  description = "The machine type to use"
  default     = "db-f1-micro"
}

variable "availability_type" {
  type        = string
  description = "Cloud SQL availability type."
  default     = "ZONAL"
}

variable "backup_enabled" {
  type        = bool
  description = "Enable automated backups."
  default     = true
}

variable "point_in_time_recovery_enabled" {
  type        = bool
  description = "Enable point-in-time recovery."
  default     = false
}

variable "deletion_protection" {
  type        = bool
  description = "Protect instance from accidental deletion."
  default     = false
}

variable "ipv4_enabled" {
  type        = bool
  description = "Whether the instance exposes a public IPv4 address."
  default     = true
}

variable "private_network" {
  type        = string
  description = "Self link of the VPC network used for private IP. Required when ipv4_enabled is false."
  default     = ""
}

variable "ssl_mode" {
  type        = string
  description = "Cloud SQL SSL enforcement mode."
  default     = "ALLOW_UNENCRYPTED_AND_ENCRYPTED"
}

variable "db_name" {
  type = string
}

variable "db_user" {
  type = string
}

variable "db_password" {
  type      = string
  sensitive = true
}

variable "iam_database_authentication" {
  type        = bool
  description = "Active le flag cloudsql.iam_authentication (auth IAM base via le connecteur Cloud SQL)."
  default     = false
}

variable "iam_service_account_email" {
  type        = string
  description = "Email du SA runtime à enregistrer comme utilisateur IAM de la base. Vide => pas d'utilisateur IAM créé."
  default     = ""
}

variable "deploy_iam_service_account_email" {
  type        = string
  description = "Email du SA de déploiement (DDL/migrations, owner des tables) à enregistrer comme utilisateur IAM de la base. Vide => non créé."
  default     = ""
}
