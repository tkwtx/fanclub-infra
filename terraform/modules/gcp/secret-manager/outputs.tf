# ESO に secretAccessor を付ける側へ渡す
output "secret_ids" {
  value = [for s in google_secret_manager_secret.main : s.secret_id]
}

# "creator-database-url" => "creator-database-url-dev" の対応
output "secret_ids_by_name" {
  value = { for k, s in google_secret_manager_secret.main : k => s.secret_id }
}
