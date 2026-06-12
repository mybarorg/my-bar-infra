variable "project_id" {
  type = string
}

variable "region" {
  type = string
}

variable "kms_rotation_period" {
  description = "Période de rotation de la clé KMS chiffrant le bucket de state."
  type        = string
  default     = "7776000s" # 90 jours
}
