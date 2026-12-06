# Cloud Run deployment

The same sandbox, hosted in GCP instead of on your laptop. LibreChat and Flowise run as Cloud Run services that scale to zero, the data moves to managed services, and nothing is open to the public internet.

```mermaid
flowchart LR
    U["Engineers<br/>(company Google accounts)"] --> IAP["IAP sign-in<br/>or IAM + run proxy"]

    subgraph gcp["GCP project"]
        IAP --> LC["Cloud Run: LibreChat"]
        IAP --> FW["Cloud Run: Flowise"]

        LC --> SM["Secret Manager<br/>config, JWT, Vertex key"]
        LC --> GCS1[("Cloud Storage<br/>uploads")]
        FW --> SQL[("Cloud SQL Postgres<br/>Flowise DB + pgvector")]
        FW --> GCS2[("Cloud Storage<br/>Flowise files")]
        FW --> SM

        LC --> VX["Vertex AI<br/>Claude + Gemini"]
        FW --> VX
        AR["Artifact Registry<br/>mirrored images"] -.-> LC
        AR -.-> FW
    end

    LC --> ATLAS[("MongoDB Atlas<br/>users + chats")]
```

## What changes compared with docker compose

| Local (docker compose) | Cloud Run |
| --- | --- |
| LibreChat and Flowise containers | Two Cloud Run services, scale to zero, one service account each |
| MongoDB container | MongoDB Atlas (free tier is enough) |
| Meilisearch container | Dropped (`SEARCH=false`); chat search is optional |
| pgvector container | Cloud SQL for PostgreSQL, reached through the Cloud SQL connector |
| `.env` and `secrets/sa.json` | Secret Manager, mounted as env vars and files |
| Local volumes | Cloud Storage buckets mounted as volumes |
| Images from Docker Hub / LibreChat registry | Mirrored into Artifact Registry (scanned, pinned) |
| localhost only | IAP sign-in, or IAM-only access through `gcloud run services proxy` |

## Deploy

**1. MongoDB Atlas.** Create a free cluster, a database user, and allow access from anywhere (Cloud Run has no fixed outbound IP unless you add Cloud NAT). Copy the connection string.

**2. Settings.**

```bash
cd cloudrun
cp terraform.tfvars.example terraform.tfvars   # project, Mongo URI, allowed users
```

**3. Create the registry, then mirror the images.** Cloud Run can't start until the images exist.

```bash
terraform init
terraform apply -target=google_artifact_registry_repository.images
./scripts/mirror-images.sh my-ai-sandbox-project us-central1
```

**4. Deploy everything else.**

```bash
terraform apply
```

**5. Give LibreChat its Vertex AI key.** LibreChat's Vertex integration reads a key file, so add one to the empty secret Terraform created. The key goes straight from gcloud into Secret Manager and never touches Terraform state:

```bash
SA=$(terraform output -raw librechat_service_account)
gcloud iam service-accounts keys create /tmp/lc-key.json --iam-account="$SA"
gcloud secrets versions add librechat-vertex-key --data-file=/tmp/lc-key.json
rm /tmp/lc-key.json
gcloud run services update librechat --region us-central1   # restart to pick it up
```

Flowise needs no key: its Vertex AI nodes use the Cloud Run service identity.

**6. Turn on pgvector once** (for Flowise's Postgres vector store):

```bash
gcloud sql connect ai-sandbox-pg --user=sandbox --database=vectors
# then: CREATE EXTENSION IF NOT EXISTS vector;
```

In Flowise's Postgres vector store node, use the same database settings Flowise itself uses (host `/cloudsql/<connection name>`, database `vectors`, user `sandbox`).

## Open the apps

- **With IAP** (`enable_iap = true`, needs a Workspace or Cloud Identity organization): open the URLs from `terraform output` and sign in with an allowed company account.
- **Without IAP** (default, works for personal projects): only accounts in `allowed_users` can call the services. Open a local tunnel:

```bash
gcloud run services proxy librechat --region us-central1 --port 3080   # http://localhost:3080
gcloud run services proxy flowise   --region us-central1 --port 3001   # http://localhost:3001
```

## Cost

Cloud Run scales to zero, so idle cost is mostly Cloud SQL (`db-f1-micro`, roughly USD 10 a month) and a little storage. Model calls are billed by Vertex AI and covered by the budget alert in `../terraform`. Run `terraform destroy` when you're done.

## Production hardening (next steps)

- Private IP for Cloud SQL and a VPC connector, so the database has no public address
- Replace LibreChat's key file with Cloud Run's service identity if LibreChat adds ADC support for Vertex
- Terraform state in a locked-down GCS bucket (the state holds generated secrets)
- Cloud Armor and a custom domain in front, Cloud Logging metrics on token usage
