variable "project_id" {
  description = "The ID of the Google Cloud project"
  type        = string
}

variable "region" {
  description = "The Google Cloud region"
  type        = string
}

variable "image_name" {
  description = "The name of the Frontend Docker image"
  type        = string
}

variable "backend_image_name" {
  description = "Docker image for NesJS backend"
  type        = string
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

variable "db_name" {
  description = "The name of the database"
  type        = string
}

variable "db_user" {
  description = "The database user"
  type        = string
}

variable "db_password" {
  description = "The database password"
  type        = string
  sensitive   = true
}

# Auth Variables
variable "auth_jwt_secret" {
  description = "JWT Secret"
  type        = string
  sensitive   = true
}

variable "auth_jwt_token_expires_in" {
  description = "JWT Token Expiration"
  type        = string
}

variable "auth_refresh_secret" {
  description = "Refresh Token Secret"
  type        = string
  sensitive   = true
}

variable "auth_refresh_token_expires_in" {
  description = "Refresh Token Expiration"
  type        = string
}

variable "auth_forgot_secret" {
  description = "Forgot Password Secret"
  type        = string
  sensitive   = true
}

variable "auth_forgot_token_expires_in" {
  description = "Forgot Password Token Expiration"
  type        = string
}

variable "auth_confirm_email_secret" {
  description = "Confirm Email Secret"
  type        = string
  sensitive   = true
}

variable "auth_confirm_email_token_expires_in" {
  description = "Confirm Email Token Expiration"
  type        = string
}

variable "admin_session_secret" {
  description = "Admin Session Secret"
  type        = string
  sensitive   = true
}

variable "admin_cookie_password" {
  description = "Admin Cookie Password"
  type        = string
  sensitive   = true
}

variable "vite_google_client_id" {
  description = "Google Client ID for Frontend"
  type        = string
}

variable "vite_google_maps_api_key" {
  description = "Google Maps API Key for Frontend"
  type        = string
}

variable "vite_api_url" {
  description = "API URL for Frontend"
  type        = string
}