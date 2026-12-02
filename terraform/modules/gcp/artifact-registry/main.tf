resource "google_artifact_registry_repository" "main" {
  project       = var.project
  location      = var.region
  repository_id = "fanclub-${var.env}"
  format        = "DOCKER"

  docker_config {
    immutable_tags = true
  }

  cleanup_policies {
    id     = "save-3-images"
    action = "KEEP"
    most_recent_versions {
      keep_count = 3
    }
  }
}
