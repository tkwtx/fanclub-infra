data "google_compute_security_policy" "my_ip" {
  project = var.project
  name    = "my-ip"
}

data "google_compute_network_endpoint_group" "gateway" {
  project = var.project
  name    = "k8s1-6ec28bd2-fanclub-fanclub-gateway-istio-80-bb5642d6"
  zone    = "asia-northeast1-a"
}
