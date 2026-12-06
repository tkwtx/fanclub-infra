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

variable "zone" {
  type    = string
  default = "asia-northeast1-a"
}

variable "network_id" {
  type = string
}

variable "subnetwork_id" {
  type = string
}
