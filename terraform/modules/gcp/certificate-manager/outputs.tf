// MEMO: target_https_proxy の certificate_map はこの URI 形式で渡す必要がある
output "map_uri" {
  value = "//certificatemanager.googleapis.com/${google_certificate_manager_certificate_map.main.id}"
}
