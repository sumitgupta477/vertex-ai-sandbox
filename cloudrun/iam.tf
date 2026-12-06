# One identity per service, each with only what it needs.

resource "google_service_account" "librechat" {
  account_id   = "librechat-run"
  display_name = "LibreChat on Cloud Run"
  depends_on   = [google_project_service.apis]
}

resource "google_service_account" "flowise" {
  account_id   = "flowise-run"
  display_name = "Flowise on Cloud Run"
  depends_on   = [google_project_service.apis]
}

# Both can call Claude and Gemini on Vertex AI.
resource "google_project_iam_member" "vertex_user" {
  for_each = {
    librechat = google_service_account.librechat.email
    flowise   = google_service_account.flowise.email
  }
  project = var.project_id
  role    = "roles/aiplatform.user"
  member  = "serviceAccount:${each.value}"
}

# Flowise reaches Cloud SQL through the Cloud SQL connector.
resource "google_project_iam_member" "flowise_sql_client" {
  project = var.project_id
  role    = "roles/cloudsql.client"
  member  = "serviceAccount:${google_service_account.flowise.email}"
}

# --------------------------------------------------------------- Who can open the apps
# Option 1 (enable_iap = true, needs a Google Workspace / Cloud Identity organization):
#   IAP signs users in with their company Google account.
# Option 2 (enable_iap = false, default): only listed accounts may invoke the services;
#   open them locally with `gcloud run services proxy` (see README).

resource "google_project_service_identity" "iap" {
  count    = var.enable_iap ? 1 : 0
  provider = google-beta
  service  = "iap.googleapis.com"
}

locals {
  apps = {
    librechat = google_cloud_run_v2_service.librechat.name
    flowise   = google_cloud_run_v2_service.flowise.name
  }
  app_user_pairs = {
    for pair in setproduct(keys(local.apps), var.allowed_users) :
    "${pair[0]}/${pair[1]}" => { app = pair[0], member = pair[1] }
  }
}

resource "google_cloud_run_v2_service_iam_member" "iap_agent_invoker" {
  for_each = var.enable_iap ? local.apps : {}
  location = var.region
  name     = each.value
  role     = "roles/run.invoker"
  member   = "serviceAccount:service-${local.project_number}@gcp-sa-iap.iam.gserviceaccount.com"

  depends_on = [google_project_service_identity.iap]
}

resource "google_iap_web_cloud_run_service_iam_member" "users" {
  for_each               = var.enable_iap ? local.app_user_pairs : {}
  provider               = google-beta
  location               = var.region
  cloud_run_service_name = local.apps[each.value.app]
  role                   = "roles/iap.httpsResourceAccessor"
  member                 = each.value.member
}

resource "google_cloud_run_v2_service_iam_member" "direct_invokers" {
  for_each = var.enable_iap ? {} : local.app_user_pairs
  location = var.region
  name     = local.apps[each.value.app]
  role     = "roles/run.invoker"
  member   = each.value.member
}
