output "cluster_name" {
  value = google_container_cluster.main.name
}

output "node_pool_name" {
  value = google_container_node_pool.main.name
}

output "service_account_email" {
  value = module.service_account.email
}
