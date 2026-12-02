# GKE のノードプールを夜間に 0 にする。復帰は手動 (scripts/dev-env.sh UP)。
#
# Cloud Scheduler から GKE API の nodePools:setSize を直接呼ぶ。
# ノード (Compute Engine の VM) が最大の費目なので、ここを 0 にする効果が一番大きい。
#
# 注意: ノードプールの自動スケーリングは無効にしておくこと。
# 有効だと、0 にしてもシステム Pod (kube-dns など) が Pending になり、
# Cluster Autoscaler がノードを復活させてしまう。

module "service_account" {
  source     = "../service-account-unit"
  account_id = "fanclub-${var.env}-gke-sched"
  project    = var.project
  roles      = ["roles/container.clusterAdmin"]
}

resource "google_cloud_scheduler_job" "scale_down" {
  project     = var.project
  region      = var.region
  name        = "gke-scale-down-${var.node_pool}"
  description = "${var.cluster}/${var.node_pool} のノードを 0 にする"
  schedule    = var.scale_down_schedule
  time_zone   = var.time_zone

  attempt_deadline = "320s"
  retry_config {
    retry_count          = 3
    min_backoff_duration = "30s"
  }

  http_target {
    uri         = "https://container.googleapis.com/v1/projects/${var.project}/locations/${var.cluster_location}/clusters/${var.cluster}/nodePools/${var.node_pool}:setSize"
    http_method = "POST"
    headers = {
      "Content-Type" = "application/json"
    }
    body = base64encode(jsonencode({
      nodeCount = 0
    }))

    oauth_token {
      service_account_email = module.service_account.email
    }
  }

  # ロールの付与が終わる前にジョブが動くと 403 になる
  depends_on = [module.service_account]
}
