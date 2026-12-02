resource "google_secret_manager_secret" "main" {
  for_each = toset(var.secret_names)

  project   = var.project
  secret_id = "${each.key}-${var.env}"

  replication {
    auto {}
  }
}
