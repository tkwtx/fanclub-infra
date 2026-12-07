module "service_account" {
  source     = "../service-account-unit"
  account_id = "fanclub-gke-${var.env}"
  project    = var.project
  roles = [
    "roles/logging.logWriter",
    "roles/monitoring.metricWriter",
    "roles/artifactregistry.reader",
  ]
}

resource "google_container_cluster" "main" {
  project  = var.project
  name     = "fanclub-${var.env}"
  location = var.zone

  network    = var.network_id
  subnetwork = var.subnetwork_id

  release_channel {
    channel = "REGULAR"
  }

  // MEMO: VPC ネイティブ。サブネットのセカンダリレンジを名前で指定する
  ip_allocation_policy {
    cluster_secondary_range_name  = "pods"
    services_secondary_range_name = "services"
  }

  private_cluster_config {
    enable_private_nodes = true
  }

  // MEMO: 認可ネットワークは空。プライベートエンドポイント経由のみに限定している
  master_authorized_networks_config {
    gcp_public_cidrs_access_enabled      = false
    private_endpoint_enforcement_enabled = true
  }

  // MEMO: KSA から GCP SA を使うため。External Secrets と creator の GCS がこれに依存する
  workload_identity_config {
    workload_pool = "${var.project}.svc.id.goog"
  }

  addons_config {
    dns_cache_config {
      enabled = true
    }

    gce_persistent_disk_csi_driver_config {
      enabled = true
    }

    // MEMO: NetworkPolicy は未使用。経路制御は Istio の AuthorizationPolicy 側でやっている
    network_policy_config {
      disabled = true
    }
  }

  default_max_pods_per_node = 110

  dns_config {
    cluster_dns = "KUBE_DNS"
  }

  logging_config {
    enable_components = ["SYSTEM_COMPONENTS"]
  }

  monitoring_config {
    enable_components = ["SYSTEM_COMPONENTS"]

    managed_prometheus {
      enabled = false
    }
  }

  deletion_protection = var.deletion_protection
}

resource "google_container_node_pool" "main" {
  project  = var.project
  name     = var.node_pool
  cluster  = google_container_cluster.main.name
  location = var.zone

  node_count        = 2
  max_pods_per_node = 110

  node_config {
    machine_type = "e2-standard-4"
    disk_size_gb = 50
    disk_type    = "pd-balanced"
    image_type   = "COS_CONTAINERD"

    service_account = module.service_account.email
    oauth_scopes = [
      "https://www.googleapis.com/auth/cloud-platform",
      "https://www.googleapis.com/auth/userinfo.email",
    ]

    metadata = {
      disable-legacy-endpoints = "true"
    }

    // MEMO: Workload Identity を使うにはノード側も GKE_METADATA が必要
    workload_metadata_config {
      mode = "GKE_METADATA"
    }

    shielded_instance_config {
      enable_integrity_monitoring = true
      enable_secure_boot          = false
    }

    kubelet_config {
      insecure_kubelet_readonly_port_enabled = "FALSE"
    }
  }

  management {
    auto_repair  = true
    auto_upgrade = true
  }

  upgrade_settings {
    strategy        = "SURGE"
    max_surge       = 1
    max_unavailable = 0
  }

  network_config {
    enable_private_nodes = true
  }

  // MEMO: Cloud Scheduler が夜間に 0 へ落とすので node_count の差分は無視する
  lifecycle {
    ignore_changes = [node_count]
  }
}

// MEMO: Gateway の NEG へ届くヘルスチェックを通す。
//       GKE が自動生成する gke-fanclub-dev-* とは別枠で、こちらだけ管理する
resource "google_compute_firewall" "health_check_to_istio" {
  project   = var.project
  name      = "allow-health-check-to-istio-gke-${var.env}"
  network   = var.network_id
  direction = "INGRESS"
  priority  = 1000

  // MEMO: Google Front End のレンジ。ここからのヘルスチェックだけ通す
  source_ranges           = ["130.211.0.0/22", "35.191.0.0/16"]
  target_service_accounts = [module.service_account.email]

  allow {
    protocol = "tcp"
    ports    = ["15021", "80"]
  }
}
