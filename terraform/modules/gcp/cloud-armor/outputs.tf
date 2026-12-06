output "security_policy_myip_self_link" {
  value = data.google_compute_security_policy.my_ip.self_link
}

output "neg_gateway_self_link" {
  value = data.google_compute_network_endpoint_group.gateway.self_link
}
