variable "env" {
  type = string
}

variable "project" {
  type = string
}

# Cloud Scheduler のジョブを置くリージョン
variable "region" {
  type    = string
  default = "asia-northeast1"
}

# クラスタのロケーション (ゾーンクラスタなのでゾーン)
variable "cluster_location" {
  type    = string
  default = "asia-northeast1-a"
}

variable "cluster" {
  type = string
}

variable "node_pool" {
  type = string
}

# 0 にする時刻 (cron)。復帰は scripts/dev-env.sh UP で手動
variable "scale_down_schedule" {
  type    = string
  default = "0 1 * * *"
}

variable "time_zone" {
  type    = string
  default = "Asia/Tokyo"
}
