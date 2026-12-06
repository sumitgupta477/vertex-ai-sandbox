# Cloud Run deployment of the sandbox.
# Same apps as docker-compose.yml, but hosted in GCP with managed data stores:
#   LibreChat -> Cloud Run (+ MongoDB Atlas, uploads in Cloud Storage)
#   Flowise   -> Cloud Run (+ Cloud SQL Postgres with pgvector, files in Cloud Storage)
# Access is private by default: IAP for company Google accounts, or IAM + `gcloud run services proxy`.

terraform {
  required_version = ">= 1.5"
  required_providers {
    google      = { source = "hashicorp/google", version = ">= 6.0" }
    google-beta = { source = "hashicorp/google-beta", version = ">= 6.0" }
    random      = { source = "hashicorp/random", version = ">= 3.5" }
  }
  # Keep state in a locked-down bucket: it contains generated secrets.
  # backend "gcs" {
  #   bucket = "my-tf-state-bucket"
  #   prefix = "vertex-ai-sandbox/cloudrun"
  # }
}

provider "google" {
  project = var.project_id
  region  = var.region
}

provider "google-beta" {
  project = var.project_id
  region  = var.region
}

data "google_project" "this" {
  project_id = var.project_id
}

locals {
  project_number = data.google_project.this.number
  services = [
    "run.googleapis.com",
    "sqladmin.googleapis.com",
    "secretmanager.googleapis.com",
    "artifactregistry.googleapis.com",
    "aiplatform.googleapis.com",
    "storage.googleapis.com",
    "iap.googleapis.com",
  ]
  # Cloud Run's deterministic URL format, used for LibreChat's DOMAIN_* settings.
  librechat_url = "https://librechat-${local.project_number}.${var.region}.run.app"
}

resource "google_project_service" "apis" {
  for_each           = toset(local.services)
  service            = each.value
  disable_on_destroy = false
}

# Private copies of the container images (scanned, pinned, and pullable by Cloud Run).
# Fill it with scripts/mirror-images.sh.
resource "google_artifact_registry_repository" "images" {
  location      = var.region
  repository_id = "ai-sandbox"
  format        = "DOCKER"
  description   = "Mirrored LibreChat and Flowise images"
  depends_on    = [google_project_service.apis]
}
