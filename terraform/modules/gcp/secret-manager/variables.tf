variable "env" {
  type = string
}

variable "project" {
  type = string
}

variable "secret_names" {
  type    = list(string)
  default = []
}
