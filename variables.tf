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
  description = "The name of the Backend Docker image"
  type        = string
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