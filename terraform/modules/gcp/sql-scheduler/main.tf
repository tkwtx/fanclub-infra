# Cloud SQL を夜間に停止する。起動は使うときに手動で行う。
#
# Cloud Scheduler から Cloud SQL Admin API を直接呼ぶ (Cloud Functions は不要)。
# activationPolicy を NEVER にすると停止、ALWAYS で起動する。
# 停止中もストレージ課金は続くが、インスタンスの時間課金は止まる。
#
# 手動で起動するとき:
#   gcloud sql instances patch <INSTANCE> --activation-policy=ALWAYS --project=<PROJECT>

locals {
  # PATCH 先。settings の一部だけ送れば他の設定は保持される
  instance_uri = {
    for name in var.instances :
    name => "https://sqladmin.googleapis.com/v1/projects/${var.project}/instances/${name}"
  }
}

# Scheduler が名乗る ID。Cloud SQL を触る権限だけを持たせる
resource "google_service_account" "main" {
  project      = var.project
  account_id   = "fanclub-${var.env}-sql-sched"
  display_name = "Cloud SQL stop/start scheduler (${var.env})"
}

# instances.update が必要。admin ではなく editor で足りる
resource "google_project_iam_member" "main" {
  project = var.project
  role    = "roles/cloudsql.editor"
  member  = "serviceAccount:${google_service_account.main.email}"
}

resource "google_cloud_scheduler_job" "stop" {
  for_each = var.instances

  project     = var.project
  region      = var.region
  name        = "sql-stop-${each.key}"
  description = "${each.key} を停止する"
  schedule    = var.stop_schedule
  time_zone   = var.time_zone

  # 失敗しても翌朝の起動までに間に合えばよいので、控えめに再試行する
  attempt_deadline = "320s"
  retry_config {
    retry_count          = 3
    min_backoff_duration = "30s"
  }

  http_target {
    uri         = local.instance_uri[each.key]
    http_method = "PATCH"
    headers = {
      "Content-Type" = "application/json"
    }
    body = base64encode(jsonencode({
      settings = {
        activationPolicy = "NEVER"
      }
    }))

    oauth_token {
      service_account_email = google_service_account.main.email
    }
  }

  depends_on = [google_project_iam_member.main]
}

