# ------------------------------------------------------------------------ LibreChat
resource "google_cloud_run_v2_service" "librechat" {
  provider            = google-beta # iap_enabled
  name                = "librechat"
  location            = var.region
  ingress             = "INGRESS_TRAFFIC_ALL"
  launch_stage        = "BETA"
  iap_enabled         = var.enable_iap
  deletion_protection = false

  template {
    service_account       = google_service_account.librechat.email
    execution_environment = "EXECUTION_ENVIRONMENT_GEN2" # needed for Cloud Storage volumes

    scaling {
      min_instance_count = 0 # scale to zero when idle
      max_instance_count = 2
    }

    containers {
      image = "${var.region}-docker.pkg.dev/${var.project_id}/ai-sandbox/librechat:${var.librechat_tag}"

      ports {
        container_port = 3080
      }

      resources {
        limits = { cpu = "1", memory = "2Gi" }
      }

      env {
        name  = "HOST"
        value = "0.0.0.0"
      }
      env {
        name  = "DOMAIN_CLIENT"
        value = local.librechat_url
      }
      env {
        name  = "DOMAIN_SERVER"
        value = local.librechat_url
      }
      env {
        name  = "CONFIG_PATH"
        value = "/config/librechat.yaml"
      }
      env {
        name  = "ENDPOINTS"
        value = "anthropic,google"
      }
      env {
        name  = "ANTHROPIC_API_KEY"
        value = "unused-when-vertex-is-configured"
      }
      env {
        name  = "GOOGLE_SERVICE_KEY_FILE"
        value = "/secrets/vertex/sa.json"
      }
      env {
        name  = "GOOGLE_LOC"
        value = "global"
      }
      env {
        name  = "GOOGLE_MODELS"
        value = var.gemini_models
      }
      env {
        name  = "SEARCH"
        value = "false" # no Meilisearch in this deployment
      }
      env {
        name  = "ALLOW_REGISTRATION"
        value = "true" # only people who pass IAP/IAM can reach the sign-up page
      }

      dynamic "env" {
        for_each = {
          CREDS_KEY          = "librechat-creds-key"
          CREDS_IV           = "librechat-creds-iv"
          JWT_SECRET         = "librechat-jwt"
          JWT_REFRESH_SECRET = "librechat-jwt-refresh"
          MONGO_URI          = "librechat-mongo-uri"
        }
        content {
          name = env.key
          value_source {
            secret_key_ref {
              secret  = google_secret_manager_secret.librechat[env.value].secret_id
              version = "latest"
            }
          }
        }
      }

      volume_mounts {
        name       = "config"
        mount_path = "/config"
      }
      volume_mounts {
        name       = "vertex-key"
        mount_path = "/secrets/vertex"
      }
      volume_mounts {
        name       = "uploads"
        mount_path = "/app/uploads"
      }
    }

    volumes {
      name = "config"
      secret {
        secret = google_secret_manager_secret.librechat["librechat-config"].secret_id
        items {
          version = "latest"
          path    = "librechat.yaml"
        }
      }
    }
    volumes {
      name = "vertex-key"
      secret {
        secret = google_secret_manager_secret.librechat_vertex_key.secret_id
        items {
          version = "latest"
          path    = "sa.json"
        }
      }
    }
    volumes {
      name = "uploads"
      gcs {
        bucket    = google_storage_bucket.librechat_uploads.name
        read_only = false
      }
    }
  }

  depends_on = [
    google_secret_manager_secret_version.librechat,
    google_secret_manager_secret_iam_member.librechat,
    google_secret_manager_secret_iam_member.librechat_vertex_key,
  ]
}

# -------------------------------------------------------------------------- Flowise
resource "google_cloud_run_v2_service" "flowise" {
  provider            = google-beta
  name                = "flowise"
  location            = var.region
  ingress             = "INGRESS_TRAFFIC_ALL"
  launch_stage        = "BETA"
  iap_enabled         = var.enable_iap
  deletion_protection = false

  template {
    service_account       = google_service_account.flowise.email
    execution_environment = "EXECUTION_ENVIRONMENT_GEN2"

    scaling {
      min_instance_count = 0
      max_instance_count = 1 # Flowise keeps some state in-process; keep one instance
    }

    containers {
      image = "${var.region}-docker.pkg.dev/${var.project_id}/ai-sandbox/flowise:${var.flowise_tag}"

      ports {
        container_port = 3000
      }

      resources {
        limits = { cpu = "1", memory = "2Gi" }
      }

      env {
        name  = "DATABASE_TYPE"
        value = "postgres"
      }
      env {
        # Unix socket directory created by the Cloud SQL volume below
        name  = "DATABASE_HOST"
        value = "/cloudsql/${google_sql_database_instance.pg.connection_name}"
      }
      env {
        name  = "DATABASE_PORT"
        value = "5432"
      }
      env {
        name  = "DATABASE_NAME"
        value = google_sql_database.flowise.name
      }
      env {
        name  = "DATABASE_USER"
        value = google_sql_user.sandbox.name
      }
      env {
        name = "DATABASE_PASSWORD"
        value_source {
          secret_key_ref {
            secret  = google_secret_manager_secret.db_password.secret_id
            version = "latest"
          }
        }
      }
      env {
        # Uploaded files, logs and the encryption key persist in Cloud Storage
        name  = "BLOB_STORAGE_PATH"
        value = "/root/.flowise/storage"
      }

      volume_mounts {
        name       = "cloudsql"
        mount_path = "/cloudsql"
      }
      volume_mounts {
        name       = "flowise-data"
        mount_path = "/root/.flowise"
      }
    }

    volumes {
      name = "cloudsql"
      cloud_sql_instance {
        instances = [google_sql_database_instance.pg.connection_name]
      }
    }
    volumes {
      name = "flowise-data"
      gcs {
        bucket    = google_storage_bucket.flowise_data.name
        read_only = false
      }
    }
  }

  depends_on = [
    google_secret_manager_secret_version.db_password,
    google_secret_manager_secret_iam_member.db_password,
    google_project_iam_member.flowise_sql_client,
  ]
}
