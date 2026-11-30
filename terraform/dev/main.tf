module "artifact_registry" {
  source  = "../modules/gcp/artifact-registry"
  env     = local.env
  project = local.project
}
