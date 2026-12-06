variable "project_id" {
  description = "GCP project that hosts the sandbox and pays for model calls."
  type        = string
}

variable "region" {
  description = "Default region for regional resources."
  type        = string
  default     = "us-east5"
}

variable "billing_account_id" {
  description = "Billing account ID (XXXXXX-XXXXXX-XXXXXX) for the budget alert."
  type        = string
}

variable "monthly_budget" {
  description = "Monthly budget for the project, in whole currency units."
  type        = number
  default     = 25
}

variable "budget_currency" {
  description = "Currency of the billing account."
  type        = string
  default     = "CAD"
}

variable "service_account_id" {
  description = "Account ID for the sandbox service account."
  type        = string
  default     = "ai-sandbox"
}

variable "developer_emails" {
  description = "Google accounts allowed to call Vertex AI directly (for Claude Code)."
  type        = list(string)
  default     = []
}
