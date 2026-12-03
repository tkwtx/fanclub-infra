module "fanclub_gke" {
  source     = "../service-account-unit"
  account_id = "fanclub-gke-${var.env}"
  project    = var.project
  roles = [
    "roles/logging.logWriter",
    "roles/monitoring.metricWriter",
    "roles/artifactregistry.reader",
  ]
}

module "bastion" {
  source     = "../service-account-unit"
  account_id = "fanclub-bastion-${var.env}"
  project    = var.project
  roles = [
    "roles/cloudsql.client",
  ]
}
