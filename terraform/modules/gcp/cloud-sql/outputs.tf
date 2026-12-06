output "instance_names" {
  value = [for i in google_sql_database_instance.main : i.name]
}

output "private_ips" {
  value = { for k, i in google_sql_database_instance.main : k => i.private_ip_address }
}
