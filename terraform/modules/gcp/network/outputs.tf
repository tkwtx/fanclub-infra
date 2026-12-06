output "network_id" {
  value = google_compute_network.main.id
}

output "network_name" {
  value = google_compute_network.main.name
}

output "subnetwork_id" {
  value = google_compute_subnetwork.main.id
}

output "psa_range_name" {
  value = google_compute_global_address.psa.name
}

output "lb_address" {
  value = google_compute_global_address.lb.address
}
