#!/usr/bin/env bash
# Copy the LibreChat and Flowise images into this project's Artifact Registry.
# Cloud Run pulls from Artifact Registry (and Docker Hub); a private copy also gives
# vulnerability scanning and a pinned, known version.
#
#   ./scripts/mirror-images.sh PROJECT_ID [REGION] [TAG]
set -euo pipefail

PROJECT_ID="${1:?usage: mirror-images.sh PROJECT_ID [REGION] [TAG]}"
REGION="${2:-us-central1}"
TAG="${3:-latest}"
REPO="${REGION}-docker.pkg.dev/${PROJECT_ID}/ai-sandbox"

gcloud auth configure-docker "${REGION}-docker.pkg.dev" --quiet

mirror() {
  local src="$1" name="$2"
  docker pull --platform linux/amd64 "$src"
  docker tag "$src" "${REPO}/${name}:${TAG}"
  docker push "${REPO}/${name}:${TAG}"
}

mirror "registry.librechat.ai/librechat-ai/librechat-dev:latest" librechat
mirror "docker.io/flowiseai/flowise:latest" flowise

echo "Images pushed to ${REPO}"
