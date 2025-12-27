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
