output "name" {
  value = google_compute_instance.main.name
}

output "service_account_email" {
  value = module.service_account.email
}
