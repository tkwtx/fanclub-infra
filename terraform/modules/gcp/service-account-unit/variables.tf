variable "account_id" {
  type = string
}

variable "project" {
  type = string
}

variable "roles" {
  type    = list(string)
  default = []
}
