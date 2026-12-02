resource "google_compute_router" "main" {
  project = var.project
  name    = "fanclub-router-${var.env}"
  region  = var.region
  network = var.network_name
}

resource "google_compute_router_nat" "main" {
  project = var.project
  name    = "fanclub-nat-${var.env}"
  router  = google_compute_router.main.name
  region  = var.region

  nat_ip_allocate_option             = "AUTO_ONLY"
  source_subnetwork_ip_ranges_to_nat = "ALL_SUBNETWORKS_ALL_IP_RANGES"

  log_config {
    enable = true
    filter = "ERRORS_ONLY"
  }
}
