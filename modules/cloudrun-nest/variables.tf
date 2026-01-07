variable "project_id" {
  type = string
}

variable "region" {
  type = string
}

variable "image_name" {
  type = string
}

variable "cloudsql_instance_connection_name" {
  type = string
}

variable "db_user" {
  type = string
}

variable "db_password" {
  type      = string
  sensitive = true
}

variable "db_name" {
  type = string
}

variable "redis_host" {
  description = "Redis host"
  type        = string
}

variable "redis_port" {
  description = "Redis port"
  type        = string
}

variable "redis_password" {
  description = "Redis password"
  type        = string
  sensitive   = true
}

variable "auth_jwt_secret" {
  type      = string
  sensitive = true
}

variable "auth_jwt_token_expires_in" {
  type = string
}

variable "auth_refresh_secret" {
  type      = string
  sensitive = true
}

variable "auth_refresh_token_expires_in" {
  type = string
}

variable "auth_forgot_secret" {
  type      = string
  sensitive = true
}

variable "auth_forgot_token_expires_in" {
  type = string
}

variable "auth_confirm_email_secret" {
  type      = string
  sensitive = true
}


variable "auth_confirm_email_token_expires_in" {
  type = string
}

variable "admin_session_secret" {
  type      = string
  sensitive = true
}

variable "admin_cookie_password" {
  type      = string
  sensitive = true
}

variable "storage_bucket_name" {
  type = string
}

variable "google_client_id" {
  type = string
}

variable "google_maps_api_key" {
  type = string
}

variable "api_url" {
  type = string
}