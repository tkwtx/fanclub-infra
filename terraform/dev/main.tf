module "artifact_registry" {
  source  = "../modules/gcp/artifact-registry"
  env     = local.env
  project = local.project
}


module "service_account" {
  source  = "../modules/gcp/service-account"
  env     = local.env
  project = local.project
}

module "cloud_storage" {
  source         = "../modules/gcp/cloud-storage"
  env            = local.env
  project        = local.project
  project_number = local.project_number
}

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
  ]
}

#######################################################
### Network
#######################################################

module "nat" {
  source  = "../modules/gcp/cloud-nat"
  env     = local.env
  project = local.project
  # network_name = module.vpc.network_name
  network_name = "fanclub-dev"
}


#######################################################
### K8s
#######################################################

module "workload_identity" {
  source         = "../modules/gcp/workload-identity"
  env            = local.env
  project        = local.project
  project_number = local.project_number
  secret_ids     = module.secret_manager.secret_ids
}


#######################################################
### Scheduler
#######################################################

module "sql_scheduler" {
  source  = "../modules/gcp/sql-scheduler"
  env     = local.env
  project = local.project

  instances = [
    "creator-${local.env}",
    "membership-${local.env}",
    "moderation-${local.env}",
    "keycloak-${local.env}",
  ]
}

module "gke_scheduler" {
  source  = "../modules/gcp/gke-scheduler"
  env     = local.env
  project = local.project

  cluster   = "fanclub-${local.env}"
  node_pool = "fanclub-node"
}
