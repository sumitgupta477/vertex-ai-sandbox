terraform {
  required_version = ">= 1.5"
  required_providers {
    google = {
      source  = "hashicorp/google"
      version = ">= 6.0"
    }
  }
}

provider "google" {
  project               = var.project_id
  region                = var.region
  user_project_override = true # bill the Budgets API call to this project
  billing_project       = var.project_id
}

data "google_project" "this" {
  project_id = var.project_id
}

# ------------------------------------------------------------------ APIs
locals {
  services = [
    "aiplatform.googleapis.com",     # Vertex AI (Claude + Gemini)
    "iam.googleapis.com",            # service accounts
    "billingbudgets.googleapis.com", # budget alerts
    "cloudresourcemanager.googleapis.com",
  ]
}

resource "google_project_service" "apis" {
  for_each           = toset(local.services)
  service            = each.value
  disable_on_destroy = false
}

# ------------------------------------------------- Least-privilege identity
# One service account shared by LibreChat, Flowise and the LangChain script.
# It can call models and nothing else.
resource "google_service_account" "sandbox" {
  account_id   = var.service_account_id
  display_name = "AI sandbox: LibreChat, Flowise, LangChain"
  depends_on   = [google_project_service.apis]
}

resource "google_project_iam_member" "vertex_user" {
  project = var.project_id
  role    = "roles/aiplatform.user" # includes aiplatform.endpoints.predict
  member  = "serviceAccount:${google_service_account.sandbox.email}"
}

# Optional: let a developer use Claude Code against Vertex AI with their own login.
resource "google_project_iam_member" "developer_vertex_user" {
  for_each = toset(var.developer_emails)
  project  = var.project_id
  role     = "roles/aiplatform.user"
  member   = "user:${each.value}"
}

# The service account key is created with gcloud, NOT here: a key created by
# Terraform would be stored in plain text in the state file.

# ----------------------------------------------------------- Budget alerts
resource "google_billing_budget" "sandbox" {
  billing_account = var.billing_account_id
  display_name    = "ai-sandbox-${var.project_id}"

  budget_filter {
    projects = ["projects/${data.google_project.this.number}"]
  }

  amount {
    specified_amount {
      currency_code = var.budget_currency
      units         = tostring(var.monthly_budget)
    }
  }

  # Email billing admins at 50%, 90% and 100% of actual spend,
  # and at 100% of forecast spend (early warning).
  threshold_rules {
    threshold_percent = 0.5
  }
  threshold_rules {
    threshold_percent = 0.9
  }
  threshold_rules {
    threshold_percent = 1.0
  }
  threshold_rules {
    threshold_percent = 1.0
    spend_basis       = "FORECASTED_SPEND"
  }

  depends_on = [google_project_service.apis]
}
