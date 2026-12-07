resource "google_compute_network" "main" {
  project                 = var.project
  name                    = "fanclub-${var.env}"
  auto_create_subnetworks = false
  routing_mode            = "REGIONAL"
  mtu                     = 1460
}

resource "google_compute_subnetwork" "main" {
  project                  = var.project
  name                     = "tokyo1-${var.env}"
  region                   = var.region
  network                  = google_compute_network.main.id
  ip_cidr_range            = "10.0.0.0/24"
  private_ip_google_access = true

  // MEMO: GKE の VPC ネイティブ用。pods はノード数、services は Service 数の上限を決める
  secondary_ip_range {
    range_name    = "pods"
    ip_cidr_range = "10.1.0.0/16"
  }

  secondary_ip_range {
    range_name    = "services"
    ip_cidr_range = "10.2.0.0/20"
  }
}

#######################################################
### Private Service Access (Cloud SQL の private IP 用)
#######################################################

resource "google_compute_global_address" "psa" {
  project       = var.project
  name          = "fanclub-${var.env}-psa"
  purpose       = "VPC_PEERING"
  address_type  = "INTERNAL"
  address       = "10.3.0.0"
  prefix_length = 16
  network       = google_compute_network.main.id
}

// MEMO: この接続が servicenetworking との VPC ピアリングを張る
resource "google_service_networking_connection" "psa" {
  network                 = google_compute_network.main.id
  service                 = "servicenetworking.googleapis.com"
  reserved_peering_ranges = [google_compute_global_address.psa.name]
}

#######################################################
### Ingress
#######################################################

// MEMO: Gateway の HTTPS LB が使う固定 IP。DNS がこれを向いている
resource "google_compute_global_address" "lb" {
  project      = var.project
  name         = "fanclub-${var.env}-ip"
  address_type = "EXTERNAL"
}
