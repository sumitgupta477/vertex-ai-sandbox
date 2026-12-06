# ------------------------------------------------- Cloud SQL: Flowise metadata + pgvector
resource "google_sql_database_instance" "pg" {
  name                = "ai-sandbox-pg"
  database_version    = "POSTGRES_15"
  region              = var.region
  deletion_protection = var.deletion_protection

  settings {
    tier              = var.sql_tier
    availability_type = "ZONAL"
    disk_autoresize   = true

    ip_configuration {
      # Public IP with no authorized networks: only the Cloud SQL connector
      # (IAM-authorized, encrypted) can reach it. Use private IP in production.
      ipv4_enabled = true
      ssl_mode     = "ENCRYPTED_ONLY"
    }

    backup_configuration {
      enabled = true
    }
  }

  depends_on = [google_project_service.apis]
}

resource "google_sql_database" "flowise" {
  name     = "flowise"
  instance = google_sql_database_instance.pg.name
}

resource "google_sql_database" "vectors" {
  name     = "vectors"
  instance = google_sql_database_instance.pg.name
}

resource "random_password" "db" {
  length  = 32
  special = false
}

resource "google_sql_user" "sandbox" {
  name     = "sandbox"
  instance = google_sql_database_instance.pg.name
  password = random_password.db.result
}

# ------------------------------------------------- Cloud Storage: files that must survive restarts
resource "google_storage_bucket" "librechat_uploads" {
  name                        = "${var.project_id}-librechat-uploads"
  location                    = var.region
  uniform_bucket_level_access = true
  public_access_prevention    = "enforced"
  force_destroy               = !var.deletion_protection
  depends_on                  = [google_project_service.apis]
}

resource "google_storage_bucket" "flowise_data" {
  name                        = "${var.project_id}-flowise-data"
  location                    = var.region
  uniform_bucket_level_access = true
  public_access_prevention    = "enforced"
  force_destroy               = !var.deletion_protection
  depends_on                  = [google_project_service.apis]
}

resource "google_storage_bucket_iam_member" "librechat_uploads" {
  bucket = google_storage_bucket.librechat_uploads.name
  role   = "roles/storage.objectUser"
  member = "serviceAccount:${google_service_account.librechat.email}"
}

resource "google_storage_bucket_iam_member" "flowise_data" {
  bucket = google_storage_bucket.flowise_data.name
  role   = "roles/storage.objectUser"
  member = "serviceAccount:${google_service_account.flowise.email}"
}
