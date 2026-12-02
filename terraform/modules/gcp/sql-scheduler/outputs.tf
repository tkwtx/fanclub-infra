output "service_account_email" {
  value = google_service_account.main.email
}

output "stop_job_names" {
  value = [for j in google_cloud_scheduler_job.stop : j.name]
}
