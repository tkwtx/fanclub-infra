// MEMO: 踏み台用の SA。cloud-sql-proxy が Cloud SQL に繋ぐのに使う
module "service_account" {
  source     = "../service-account-unit"
  account_id = "fanclub-bastion-${var.env}"
  project    = var.project
  roles = [
    "roles/cloudsql.client",
  ]
}

resource "google_compute_instance" "main" {
  project      = var.project
  name         = "fanclub-bastion-${var.env}"
  zone         = var.zone
  machine_type = "e2-micro"

  key_revocation_action_type = "NONE"

  boot_disk {
    auto_delete = true
    device_name = "fanclub-bastion-${var.env}"

    initialize_params {
      image = "debian-cloud/debian-13"
      size  = 10
      type  = "pd-standard"
    }
  }

  network_interface {
    network    = var.network_id
    subnetwork = var.subnetwork_id
    network_ip = "10.0.0.13"
  }

  service_account {
    email  = module.service_account.email
    scopes = ["cloud-platform"]
  }

  // MEMO: port-forwarding用
  metadata = {
    startup-script = trimspace(<<-EOT
      cloud-sql-proxy --private-ip --address=0.0.0.0 \
        "${var.project}:${var.region}:creator-${var.env}?port=5432" \
        "${var.project}:${var.region}:membership-${var.env}?port=5433"\
        "${var.project}:${var.region}:moderation-${var.env}?port=5434" \
        "${var.project}:${var.region}:keycloak-${var.env}?port=5435"
    EOT
    )
  }

  scheduling {
    preemptible                 = true
    automatic_restart           = false
    on_host_maintenance         = "TERMINATE"
    provisioning_model          = "SPOT"
    instance_termination_action = "STOP"
  }

  shielded_instance_config {
    enable_integrity_monitoring = true
    enable_secure_boot          = false
    enable_vtpm                 = true
  }

  allow_stopping_for_update = true

  lifecycle {
    ignore_changes = [
      // MEMO: 手で起動・停止するので起動状態の差分は無視する
      desired_status,

      // MEMO: API が既定値（0 秒）のブロックを必ず返すため、毎回差分になる
      scheduling[0].preemption_notice_duration,
    ]
  }
}

resource "google_compute_firewall" "iap_to_bastion" {
  project   = var.project
  name      = "allow-ssh-from-iap-to-bastion-${var.env}"
  network   = var.network_id
  direction = "INGRESS"
  priority  = 1000

  // MEMO: IAP の TCP 転送レンジ。踏み台に外部 IP を付けずに届かせるため
  source_ranges           = ["35.235.240.0/20"]
  target_service_accounts = [module.service_account.email]

  allow {
    protocol = "tcp"
    ports    = ["22", "5432-5435"]
  }
}
