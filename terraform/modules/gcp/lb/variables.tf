variable "env" {
  type = string
}

variable "project" {
  type = string
}

variable "domain" {
  type    = string
  default = "fanclub.tkwtx.com"
}

variable "lb_address" {
  type = string
}

// MEMO: certificate-manager モジュールの map_uri 出力を渡す
//       （//certificatemanager.googleapis.com/projects/... の形式）
variable "certificate_map" {
  type = string
}

variable "security_policy" {
  type    = string
  default = null
}

variable "gateway_neg" {
  type = string
}
