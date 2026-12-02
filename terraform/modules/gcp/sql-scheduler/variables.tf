variable "env" {
  type = string
}

variable "project" {
  type = string
}

variable "region" {
  type    = string
  default = "asia-northeast1"
}

# 停止・起動の対象にする Cloud SQL インスタンス名
variable "instances" {
  type = set(string)
}

# 停止する時刻 (cron)。起動は手動で行う
variable "stop_schedule" {
  type    = string
  default = "0 1 * * *"
}

variable "time_zone" {
  type    = string
  default = "Asia/Tokyo"
}
