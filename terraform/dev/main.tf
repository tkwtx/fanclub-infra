module "artifact_registry" {
  source  = "../modules/gcp/artifact-registry"
  env     = local.env
  project = local.project
}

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

module "nat" {
  source  = "../modules/gcp/cloud-nat"
  env     = local.env
  project = local.project
  # network_name = module.vpc.network_name
  network_name = "fanclub-dev"
}

module "service_account" {
  source  = "../modules/gcp/service-account"
  env     = local.env
  project = local.project
}

module "gke_scheduler" {
  source  = "../modules/gcp/gke-scheduler"
  env     = local.env
  project = local.project

  cluster   = "fanclub-${local.env}"
  node_pool = "fanclub-node"
}
