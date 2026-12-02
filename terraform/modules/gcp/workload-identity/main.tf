locals {
  eso_principal = "principal://iam.googleapis.com/projects/${var.project_number}/locations/global/workloadIdentityPools/${var.project}.svc.id.goog/subject/ns/external-secrets/sa/${var.eso_ksa_name}"
}

module "eso" {
  source     = "../service-account-unit"
  account_id = "fanclub-${var.env}-eso"
  project    = var.project
  roles      = []
}

resource "google_secret_manager_secret_iam_member" "eso" {
  for_each  = toset(var.secret_ids)
  project   = var.project
  secret_id = each.key
  role      = "roles/secretmanager.secretAccessor"
  member    = "serviceAccount:${module.eso.email}"
}

resource "google_service_account_iam_member" "eso_wi" {
  service_account_id = "projects/${var.project}/serviceAccounts/${module.eso.email}"
  role               = "roles/iam.workloadIdentityUser"
  member             = "serviceAccount:${var.project}.svc.id.goog[external-secrets/${var.eso_ksa_name}]"
}
