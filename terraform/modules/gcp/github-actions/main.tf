module "github_ci" {
  source     = "../service-account-unit"
  account_id = "fanclub-github-ci-${var.env}"
  project    = var.project
}

resource "google_iam_workload_identity_pool" "github" {
  project                   = var.project
  workload_identity_pool_id = "github"
}

resource "google_iam_workload_identity_pool_provider" "github" {
  project                            = var.project
  workload_identity_pool_id          = google_iam_workload_identity_pool.github.workload_identity_pool_id
  workload_identity_pool_provider_id = "github"
  attribute_mapping = {
    "google.subject"       = "assertion.sub"
    "attribute.repository" = "assertion.repository"
  }
  attribute_condition = var.condition
  oidc {
    issuer_uri = "https://token.actions.githubusercontent.com"
  }
}

resource "google_service_account_iam_member" "github_ci_wi" {
  service_account_id = "projects/${var.project}/serviceAccounts/${module.github_ci.email}"
  role               = "roles/iam.workloadIdentityUser"
  member             = "principalSet://iam.googleapis.com/${google_iam_workload_identity_pool.github.name}/attribute.repository/tkwtx/fanclub"
}

resource "google_artifact_registry_repository_iam_member" "github_ci" {
  project    = var.project
  location   = "asia-northeast1"
  repository = "fanclub-${var.env}"
  role       = "roles/artifactregistry.writer"
  member     = "serviceAccount:${module.github_ci.email}"
}

resource "google_storage_bucket_iam_member" "github_ci_frontend" {
  for_each = toset([
    "roles/storage.objectUser",
    "roles/storage.legacyBucketReader",
  ])
  bucket = "fanclub-frontend-${var.env}"
  role   = each.key
  member = "serviceAccount:${module.github_ci.email}"
}
