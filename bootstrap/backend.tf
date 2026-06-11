terraform {
  backend "gcs" {
    bucket = "mybar-472412-terraform-state"
    prefix = "my-bar-infra-bootstrap"
  }
}
