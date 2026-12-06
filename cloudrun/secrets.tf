# Every secret lives in Secret Manager and is readable only by the service that uses it.

resource "random_id" "creds_key" { byte_length = 32 } # LibreChat CREDS_KEY: 32 bytes as hex
resource "random_id" "creds_iv" { byte_length = 16 }  # LibreChat CREDS_IV: 16 bytes as hex
resource "random_id" "jwt" { byte_length = 32 }
resource "random_id" "jwt_refresh" { byte_length = 32 }

locals {
  librechat_secrets = {
    "librechat-creds-key"   = random_id.creds_key.hex
    "librechat-creds-iv"    = random_id.creds_iv.hex
    "librechat-jwt"         = random_id.jwt.hex
    "librechat-jwt-refresh" = random_id.jwt_refresh.hex
    "librechat-mongo-uri"   = var.mongo_uri
    "librechat-config"      = file("${path.module}/librechat.cloudrun.yaml")
  }
}

resource "google_secret_manager_secret" "librechat" {
  for_each  = local.librechat_secrets
  secret_id = each.key
  replication {
    auto {}
  }
  depends_on = [google_project_service.apis]
}

resource "google_secret_manager_secret_version" "librechat" {
  for_each    = local.librechat_secrets
  secret      = google_secret_manager_secret.librechat[each.key].id
  secret_data = each.value
}

resource "google_secret_manager_secret_iam_member" "librechat" {
  for_each  = local.librechat_secrets
  secret_id = google_secret_manager_secret.librechat[each.key].id
  role      = "roles/secretmanager.secretAccessor"
  member    = "serviceAccount:${google_service_account.librechat.email}"
}

# LibreChat's Vertex AI integration reads a service account key FILE.
# Terraform creates only the empty secret; you add the key with gcloud (see README),
# so the private key never lands in Terraform state.
resource "google_secret_manager_secret" "librechat_vertex_key" {
  secret_id = "librechat-vertex-key"
  replication {
    auto {}
  }
  depends_on = [google_project_service.apis]
}

resource "google_secret_manager_secret_iam_member" "librechat_vertex_key" {
  secret_id = google_secret_manager_secret.librechat_vertex_key.id
  role      = "roles/secretmanager.secretAccessor"
  member    = "serviceAccount:${google_service_account.librechat.email}"
}

# Flowise needs no key at all: it uses its Cloud Run identity (ADC).
resource "google_secret_manager_secret" "db_password" {
  secret_id = "ai-sandbox-db-password"
  replication {
    auto {}
  }
  depends_on = [google_project_service.apis]
}

resource "google_secret_manager_secret_version" "db_password" {
  secret      = google_secret_manager_secret.db_password.id
  secret_data = random_password.db.result
}

resource "google_secret_manager_secret_iam_member" "db_password" {
  secret_id = google_secret_manager_secret.db_password.id
  role      = "roles/secretmanager.secretAccessor"
  member    = "serviceAccount:${google_service_account.flowise.email}"
}
