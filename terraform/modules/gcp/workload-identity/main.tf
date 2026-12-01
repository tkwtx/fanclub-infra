locals {
  eso_principal = "principal://iam.googleapis.com/projects/${var.project_number}/locations/global/workloadIdentityPools/${var.project}.svc.id.goog/subject/ns/external-secrets/sa/${var.eso_ksa_name}"
}

resource "google_secret_manager_secret_iam_member" "eso" {
  for_each  = toset(var.secret_ids)
  project   = var.project
  secret_id = each.key
  role      = "roles/secretmanager.secretAccessor"
  member    = local.eso_principal
}
