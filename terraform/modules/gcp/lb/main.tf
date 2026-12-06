#######################################################
### Backend
#######################################################

// MEMO: アプリのポートではなく istio-proxy の 15021 を見る。
//       Istio Gateway が受けられる状態かどうかの判定になる
resource "google_compute_health_check" "istio_gw" {
  project             = var.project
  name                = "istio-gw-hc"
  check_interval_sec  = 5
  timeout_sec         = 5
  healthy_threshold   = 2
  unhealthy_threshold = 2

  http_health_check {
    port               = 15021
    port_specification = "USE_FIXED_PORT"
    request_path       = "/healthz/ready"
    proxy_header       = "NONE"
  }
}

resource "google_compute_backend_service" "api" {
  project               = var.project
  name                  = "fanclub-api-${var.env}"
  protocol              = "HTTP"
  port_name             = "http"
  load_balancing_scheme = "EXTERNAL_MANAGED"
  timeout_sec           = 300
  locality_lb_policy    = "ROUND_ROBIN"
  session_affinity      = "NONE"
  health_checks         = [google_compute_health_check.istio_gw.id]

  connection_draining_timeout_sec = 300

  // MEMO: 自宅 IP だけに絞っている唯一の仕掛け。外すとインターネット全体に開く。
  //       ポリシー本体は Terraform 管理外なので self_link を渡すだけにしている
  security_policy = var.security_policy

  // MEMO: GKE の NEG コントローラが fanclub-gateway-istio Service から作る NEG。
  //       名前にクラスタ UID のハッシュが入るので、クラスタを作り直すと変わる
  backend {
    group                 = var.gateway_neg
    balancing_mode        = "RATE"
    capacity_scaler       = 1
    max_rate_per_endpoint = 100
  }

  log_config {
    enable = false
  }
}

resource "google_compute_backend_bucket" "frontend" {
  project     = var.project
  name        = "fanclub-frontend-${var.env}"
  bucket_name = "fanclub-frontend-${var.env}"
  enable_cdn  = true

  cdn_policy {
    cache_mode         = "CACHE_ALL_STATIC"
    client_ttl         = 3600
    default_ttl        = 3600
    max_ttl            = 86400
    negative_caching   = false
    request_coalescing = true
    serve_while_stale  = 0
  }
}

#######################################################
### Frontend
#######################################################

resource "google_compute_url_map" "main" {
  project         = var.project
  name            = "fanclub-${var.env}"
  default_service = google_compute_backend_bucket.frontend.id

  host_rule {
    hosts        = ["app-${var.env}.${var.domain}"]
    path_matcher = "path-matcher-1"
  }

  host_rule {
    hosts = [
      "keycloak-${var.env}.${var.domain}",
      "argocd-${var.env}.${var.domain}",
    ]
    path_matcher = "path-matcher-2"
  }

  // MEMO: app- は静的配信が既定。/api/* だけクラスタへ回す
  path_matcher {
    name            = "path-matcher-1"
    default_service = google_compute_backend_bucket.frontend.id

    path_rule {
      paths   = ["/api/*"]
      service = google_compute_backend_service.api.id
    }

    path_rule {
      paths = ["/auth/*"]

      url_redirect {
        host_redirect          = "keycloak-${var.env}.${var.domain}"
        redirect_response_code = "FOUND"
        strip_query            = false
      }
    }
  }

  // MEMO: keycloak- と argocd- は全部クラスタへ
  path_matcher {
    name            = "path-matcher-2"
    default_service = google_compute_backend_service.api.id
  }
}

resource "google_compute_target_https_proxy" "main" {
  project         = var.project
  name            = "fanclub-${var.env}-target-proxy-2"
  url_map         = google_compute_url_map.main.id
  certificate_map = var.certificate_map
}

resource "google_compute_global_forwarding_rule" "https" {
  project               = var.project
  name                  = "fanclub-https-${var.env}"
  target                = google_compute_target_https_proxy.main.id
  ip_address            = var.lb_address
  port_range            = "443"
  load_balancing_scheme = "EXTERNAL_MANAGED"
}
