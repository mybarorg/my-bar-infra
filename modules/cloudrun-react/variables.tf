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

variable "deletion_protection" {
  description = "Protection contre la suppression du service (true conseillé en prod)."
  type        = bool
  default     = false
}

variable "min_instances" {
  description = "Minimum number of Cloud Run instances kept warm."
  type        = number
  default     = 0
}

variable "max_instances" {
  description = "Maximum number of Cloud Run instances the service can scale to."
  type        = number
  default     = 100
}

variable "cpu_limit" {
  description = "CPU limit per Cloud Run instance (e.g. \"1000m\", \"2\")."
  type        = string
  default     = "1000m"
}

variable "memory_limit" {
  description = "Memory limit per Cloud Run instance (e.g. \"512Mi\", \"1Gi\")."
  type        = string
  default     = "512Mi"
}
