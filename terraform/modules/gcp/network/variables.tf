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

variable "gke_service_account" {
  type = string
}

variable "bastion_service_account" {
  type = string
}
