resource "google_storage_bucket_iam_member" "creator_media" {
  bucket = "fanclub-media-${var.env}"
  role   = "roles/storage.objectUser"
  member = "principal://iam.googleapis.com/projects/${var.project_number}/locations/global/workloadIdentityPools/${var.project}.svc.id.goog/subject/ns/fanclub/sa/creator-sa"
}
