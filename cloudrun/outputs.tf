output "librechat_url" {
  value = google_cloud_run_v2_service.librechat.uri
}

output "flowise_url" {
  value = google_cloud_run_v2_service.flowise.uri
}

output "librechat_service_account" {
  description = "Create the Vertex AI key for this account and store it in the librechat-vertex-key secret."
  value       = google_service_account.librechat.email
}

output "cloudsql_connection_name" {
  value = google_sql_database_instance.pg.connection_name
}

output "artifact_registry" {
  value = "${var.region}-docker.pkg.dev/${var.project_id}/${google_artifact_registry_repository.images.repository_id}"
}
