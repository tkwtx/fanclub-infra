variable "env" {
  type = string
}

variable "project" {
  type = string
}

variable "zone" {
  type    = string
  default = "asia-northeast1-a"
}

variable "node_pool" {
  type    = string
  default = "fanclub-node"
}

variable "network_id" {
  type = string
}

variable "subnetwork_id" {
  type = string
}

variable "deletion_protection" {
  type    = bool
  default = false
}
