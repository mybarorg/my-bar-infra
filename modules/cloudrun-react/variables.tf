variable "project_id" {
  type = string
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
