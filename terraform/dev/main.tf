#######################################################
### Artifact Registry
#######################################################

module "artifact_registry" {
  source  = "../modules/gcp/artifact-registry"
  env     = local.env
  project = local.project
}


#######################################################
### GCS
#######################################################

module "cloud_storage" {
  source         = "../modules/gcp/cloud-storage"
  env            = local.env
  project        = local.project
  project_number = local.project_number
}


#######################################################
### Secret Manager
#######################################################

module "secret_manager" {
  source  = "../modules/gcp/secret-manager"
  env     = local.env
  project = local.project
  secret_names = [
    # Service DB DNS
    "creator-database-url",
    "membership-database-url",
    "moderation-database-url",

    # Keycloak
    "keycloak-db-username",
    "keycloak-db-password",
    "keycloak-admin-password",
    "keycloak-client-secret",
    "keycloak-admin-client-secret",

    # サービス間 gRPC の共有トークン
    "internal-service-token",

    # otel-collector が New Relic に送るときの認証
    "newrelic-license-key",

    "smtp-username",
    "smtp-password",

    "argocd-github-oidc-client-id",
    "argocd-github-oidc-client-secret",

    "trusted-proxy-cidrs",
  ]
}


#######################################################
### Network
#######################################################

module "network" {
  source  = "../modules/gcp/network"
  env     = local.env
  project = local.project
}

module "nat" {
  source       = "../modules/gcp/cloud-nat"
  env          = local.env
  project      = local.project
  network_name = module.network.network_name
}

module "bastion" {
  source  = "../modules/gcp/bastion"
  env     = local.env
  project = local.project

  network_id    = module.network.network_id
  subnetwork_id = module.network.subnetwork_id
}


#######################################################
### K8s
#######################################################

module "gke" {
  source  = "../modules/gcp/gke"
  env     = local.env
  project = local.project

  network_id    = module.network.network_id
  subnetwork_id = module.network.subnetwork_id
}

module "workload_identity" {
  source         = "../modules/gcp/workload-identity"
  env            = local.env
  project        = local.project
  project_number = local.project_number
  secret_ids     = module.secret_manager.secret_ids
}


#######################################################
### Certificate
#######################################################

module "certificate_manager" {
  source  = "../modules/gcp/certificate-manager"
  env     = local.env
  project = local.project
}


#######################################################
### Cloud Armor
#######################################################

module "cloud_armor" {
  source  = "../modules/gcp/cloud-armor"
  project = local.project
}


#######################################################
### Load Balancer
#######################################################

module "lb" {
  source  = "../modules/gcp/lb"
  env     = local.env
  project = local.project

  lb_address      = module.network.lb_address
  certificate_map = module.certificate_manager.map_uri
  security_policy = module.cloud_armor.security_policy_myip_self_link
  gateway_neg     = module.cloud_armor.neg_gateway_self_link
}


#######################################################
### Database
#######################################################

module "cloud_sql" {
  source  = "../modules/gcp/cloud-sql"
  env     = local.env
  project = local.project

  network_id = module.network.network_id

  instances = {
    creator    = { backup_start_time = "12:00", allocated_ip_range = module.network.psa_range_name }
    membership = { backup_start_time = "09:00", allocated_ip_range = module.network.psa_range_name }
    moderation = { backup_start_time = "21:00", allocated_ip_range = module.network.psa_range_name }
    keycloak   = { backup_start_time = "08:00" }
  }

  depends_on = [module.network]
}


#######################################################
### Scheduler
#######################################################

module "sql_scheduler" {
  source  = "../modules/gcp/sql-scheduler"
  env     = local.env
  project = local.project

  instances = module.cloud_sql.instance_names
}

module "gke_scheduler" {
  source  = "../modules/gcp/gke-scheduler"
  env     = local.env
  project = local.project

  cluster   = module.gke.cluster_name
  node_pool = module.gke.node_pool_name
}

#######################################################
### new relic integration
#######################################################

module "newrelic_integration" {
  source                   = "../modules/gcp/newrelic"
  project                  = local.project
  newrelic_service_account = var.newrelic_service_account
}


#######################################################
### GitHub Actions
#######################################################

module "github_actions" {
  source    = "../modules/gcp/github-actions"
  project   = local.project
  env       = local.env
  condition = "assertion.repository == 'tkwtx/fanclub' && assertion.ref == 'refs/heads/develop'"
}
