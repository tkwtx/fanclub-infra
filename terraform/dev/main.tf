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
