terraform {
  required_version = "~> 1.16.4"

  required_providers {
    google = {
      source  = "hashicorp/google"
      version = "~> 8.0"
    }
  }
}

provider "google" {
  project                     = local.project
  impersonate_service_account = "fanclub-terraform-dev@fanclub-tkwtx-dev.iam.gserviceaccount.com"
}
