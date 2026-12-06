// MEMO: FIXED_RECORD なので、ドメイン側に _acme-challenge の CNAME を置くと
//       証明書の発行・更新が自動で回る。レコードの値は dns_record 出力で取れる
resource "google_certificate_manager_dns_authorization" "main" {
  project = var.project
  name    = "dns-authz-${replace(var.domain, ".", "-")}"
  domain  = var.domain
  type    = "FIXED_RECORD"
}

resource "google_certificate_manager_certificate" "main" {
  project = var.project
  name    = "${replace(var.domain, ".", "-")}-global"

  managed {
    domains            = ["*.${var.domain}"]
    dns_authorizations = [google_certificate_manager_dns_authorization.main.id]
  }
}

// MEMO: 証明書マップは env 単位。target proxy はマップ 1 個だけを参照する
resource "google_certificate_manager_certificate_map" "main" {
  project = var.project
  name    = "fanclub-${var.env}"
}

resource "google_certificate_manager_certificate_map_entry" "main" {
  project      = var.project
  name         = "fanclub-${var.env}"
  map          = google_certificate_manager_certificate_map.main.name
  certificates = [google_certificate_manager_certificate.main.id]
  matcher      = "PRIMARY"
}
