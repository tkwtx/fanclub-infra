variable "env" {
  type = string
}

variable "project_number" {
  type = number
}

variable "project" {
  type = string
}

variable "eso_ksa_name" {
  type    = string
  default = "eso-sa"
}

variable "secret_ids" {
  type    = list(string)
  default = []
}
