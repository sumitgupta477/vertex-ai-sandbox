variable "project_id" {
  description = "GCP project for the deployment (can be the same one as ../terraform)."
  type        = string
}

variable "region" {
  description = "Region for Cloud Run, Cloud SQL, Artifact Registry and buckets."
  type        = string
  default     = "us-central1"
}

variable "mongo_uri" {
  description = "MongoDB connection string for LibreChat, e.g. from a MongoDB Atlas free cluster."
  type        = string
  sensitive   = true
}

variable "allowed_users" {
  description = "Who may open the apps, e.g. [\"user:you@example.com\", \"group:ai-sandbox@example.com\"]."
  type        = list(string)
}

variable "enable_iap" {
  description = "Put IAP sign-in in front of both apps. Needs a Workspace/Cloud Identity organization."
  type        = bool
  default     = false
}

variable "gemini_models" {
  description = "Comma-separated Gemini model IDs shown in LibreChat."
  type        = string
  default     = "gemini-2.5-flash,gemini-2.5-pro"
}

variable "librechat_tag" {
  description = "Tag of the mirrored LibreChat image in Artifact Registry."
  type        = string
  default     = "latest"
}

variable "flowise_tag" {
  description = "Tag of the mirrored Flowise image in Artifact Registry."
  type        = string
  default     = "latest"
}

variable "sql_tier" {
  description = "Cloud SQL machine tier. db-f1-micro is the cheapest; use a dedicated-core tier for real teams."
  type        = string
  default     = "db-f1-micro"
}

variable "deletion_protection" {
  description = "Protect the database and buckets from terraform destroy."
  type        = bool
  default     = false
}
