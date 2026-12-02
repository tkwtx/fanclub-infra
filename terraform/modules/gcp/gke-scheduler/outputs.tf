output "service_account_email" {
  value = module.service_account.email
}

output "scale_down_job_name" {
  value = google_cloud_scheduler_job.scale_down.name
}
