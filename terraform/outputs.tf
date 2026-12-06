output "service_account_email" {
  description = "Create a key for this account with gcloud and save it as secrets/sa.json."
  value       = google_service_account.sandbox.email
}

output "budget_name" {
  value = google_billing_budget.sandbox.name
}
