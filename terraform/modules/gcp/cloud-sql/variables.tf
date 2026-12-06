variable "env" {
  type = string
}

variable "project" {
  type = string
}

variable "deletion_protection" {
  type    = bool
  default = false
}

variable "region" {
  type    = string
  default = "asia-northeast1"
}

variable "network_id" {
  type = string
}

// MEMO: キーがインスタンス名とデータベース名の接頭辞になる（creator -> creator-dev / creator）
variable "instances" {
  type = map(object({
    backup_start_time  = string
    allocated_ip_range = optional(string)
  }))
}
