resource "google_project_iam_member" "newrelic" {
  for_each = toset([
    "roles/viewer",
    "roles/serviceusage.serviceUsageConsumer",
  ])
  project = var.project
  role    = each.key
  member  = "serviceAccount:${var.newrelic_service_account}"
}
