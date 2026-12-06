#!/usr/bin/env bash
# Fill the blank secrets in .env with random values.
# CREDS_KEY must be 32 bytes (64 hex chars) and CREDS_IV 16 bytes (32 hex chars).
set -euo pipefail
cd "$(dirname "$0")/.."

[ -f .env ] || cp .env.example .env

set_if_blank() {
  local key="$1" value="$2"
  if grep -qE "^${key}=$" .env; then
    sed -i.bak "s|^${key}=$|${key}=${value}|" .env && rm -f .env.bak
    echo "set ${key}"
  fi
}

set_if_blank CREDS_KEY          "$(openssl rand -hex 32)"
set_if_blank CREDS_IV           "$(openssl rand -hex 16)"
set_if_blank JWT_SECRET         "$(openssl rand -hex 32)"
set_if_blank JWT_REFRESH_SECRET "$(openssl rand -hex 32)"
set_if_blank MEILI_MASTER_KEY   "$(openssl rand -hex 16)"
set_if_blank PGVECTOR_PASSWORD  "$(openssl rand -hex 16)"

echo "done: .env is ready (keep it out of git)"
