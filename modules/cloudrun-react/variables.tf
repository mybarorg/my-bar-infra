variable "project_id" {
  type = string
}

variable "service_name" {
  description = "Name of the Cloud Run service and Artifact Registry repository."
  type        = string
}

variable "region" {
  type = string
}

variable "image_name" {
  type = string
}

variable "allow_unauthenticated" {
  description = "Whether to allow unauthenticated public access."
  type        = bool
  default     = true
}
