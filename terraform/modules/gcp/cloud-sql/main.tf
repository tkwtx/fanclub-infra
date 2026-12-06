resource "google_sql_database_instance" "main" {
  for_each = var.instances

  project          = var.project
  name             = "${each.key}-${var.env}"
  region           = var.region
  database_version = "POSTGRES_17"

  deletion_protection = var.deletion_protection

  settings {
    tier              = "db-f1-micro"
    edition           = "ENTERPRISE"
    availability_type = "ZONAL"
    activation_policy = "ALWAYS"

    // MEMO: provider の既定は true なので、現状に合わせて明示的に切っておく
    disk_autoresize             = false
    enable_dataplex_integration = true

    ip_configuration {
      ipv4_enabled       = false
      private_network    = var.network_id
      allocated_ip_range = each.value.allocated_ip_range
      ssl_mode           = "ENCRYPTED_ONLY"
      server_ca_mode     = "GOOGLE_MANAGED_CAS_CA"

      // MEMO: PSC は未使用。API が既定値つきのブロックを必ず返すので、
      //       省略すると毎回 null 化の差分が出る（ignore_changes では届かない深さ）
      psc_config {
        psc_enabled                        = false
        psc_auto_connection_policy_enabled = false
        psc_auto_dns_enabled               = false
        psc_write_endpoint_dns_enabled     = false
        allowed_consumer_projects          = []
      }
    }

    database_flags {
      name  = "cloudsql.iam_authentication"
      value = "on"
    }

    // MEMO: Cloud SQL が既定で有効にしているポリシー。省略すると無効化されてしまう
    password_validation_policy {
      enable_password_policy      = true
      complexity                  = "COMPLEXITY_DEFAULT"
      disallow_username_substring = true
      min_length                  = 8
    }

    backup_configuration {
      enabled                        = true
      start_time                     = each.value.backup_start_time
      location                       = "asia"
      point_in_time_recovery_enabled = true
      transaction_log_retention_days = 7

      backup_retention_settings {
        retained_backups = 7
        retention_unit   = "COUNT"
      }
    }
  }

  // MEMO: 停止していていることもあるのでこれは無視
  lifecycle {
    ignore_changes = [settings[0].activation_policy]
  }
}

resource "google_sql_database" "main" {
  for_each = var.instances

  project   = var.project
  name      = each.key
  instance  = google_sql_database_instance.main[each.key].name
  charset   = "UTF8"
  collation = "en_US.UTF8"
}
