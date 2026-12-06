# Vertex AI sandbox: LibreChat, Flowise, LangChain and Claude Code

A small, self-hosted AI sandbox where every model call goes through **Vertex AI in your own GCP project**. Run it on your laptop with Docker, or host it on **Cloud Run** with the Terraform in `cloudrun/`.

- **LibreChat**: chat UI for Claude and Gemini
- **Flowise**: drag-and-drop builder for RAG and agent flows
- **LangChain script**: the same RAG pipeline in code, with per-call token logging
- **Claude Code**: pointed at Vertex AI instead of Anthropic's public API
- **Terraform**: Vertex AI API, a least-privilege service account and a budget alert

Nothing calls a public consumer AI service. Billing, quotas, access and cost alerts all sit in one GCP project.

## Architecture

```mermaid
flowchart LR
    subgraph dev["Developer machine"]
        CC["Claude Code<br/>CLAUDE_CODE_USE_VERTEX=1"]
        PY["LangChain script<br/>langchain/rag.py"]
    end

    subgraph compose["docker compose"]
        LC["LibreChat :3080"]
        MDB[("MongoDB<br/>users + chats")]
        MS[("Meilisearch<br/>chat search")]
        FW["Flowise :3001"]
        PG[("Postgres + pgvector<br/>embeddings")]
    end

    subgraph gcp["GCP project (Terraform)"]
        SA["Service account<br/>roles/aiplatform.user"]
        subgraph vertex["Vertex AI"]
            CL["Claude<br/>(Model Garden)"]
            GM["Gemini"]
            EM["text-embedding-005"]
        end
        BUD["Budget alert<br/>50% / 90% / 100%"]
    end

    LC --> MDB
    LC --> MS
    FW --> PG
    PY --> PG

    LC -- "sa.json" --> SA
    FW -- "sa.json (ADC)" --> SA
    PY -- "ADC" --> SA
    CC -- "gcloud ADC" --> vertex
    SA --> vertex

    FW -. embeddings .-> EM
    PY -. embeddings .-> EM
    vertex -. "spend" .-> BUD
```

**How a question flows through the RAG path (Flowise or `rag.py`):**

```mermaid
sequenceDiagram
    participant U as User
    participant A as Flowise / rag.py
    participant E as Vertex AI embeddings
    participant V as pgvector
    participant M as Gemini or Claude on Vertex AI
    U->>A: question
    A->>E: embed question
    E-->>A: vector
    A->>V: nearest 3 chunks
    V-->>A: chunks + source file names
    A->>M: question + chunks (as delimited data)
    M-->>A: answer + token usage
    A-->>U: answer with sources
    Note over A: logs model, input/output tokens, latency as one JSON line
```

## Repo layout

| Path | What it is |
| --- | --- |
| `terraform/` | Enables Vertex AI, creates the `ai-sandbox` service account (Vertex AI User only), grants developers access, and sets a monthly budget alert |
| `docker-compose.yml` | LibreChat + MongoDB + Meilisearch, Flowise, Postgres/pgvector |
| `librechat.yaml` | Claude via Vertex AI (`global` endpoint) with model mapping |
| `.env.example` | Gemini via Vertex AI, endpoint list, secret placeholders |
| `scripts/gen-secrets.sh` | Fills LibreChat and database secrets with random values |
| `langchain/rag.py` | Ingest docs into pgvector and answer questions with Gemini or Claude |
| `langchain/docs/` | Two sample documents (a proxy/certificate SOP and an AI usage policy) |
| `docs/flowise-rag-flow.md` | Step-by-step Flowise chatflow for the same RAG pipeline |
| `claude-code/` | Claude Code on Vertex AI: wizard, env vars, settings file, common errors |
| `cloudrun/` | The same apps hosted on Cloud Run: Cloud SQL (pgvector), MongoDB Atlas, Secret Manager, Cloud Storage volumes, Artifact Registry, IAP |

## Setup

### 0. Prerequisites

- A GCP project with billing, `gcloud`, Terraform 1.5+, Docker with Compose
- In **Model Garden**, enable the Claude models you want. Gemini needs no enablement.
- New projects can start with **zero quota for Claude models** (requests fail with `429 RESOURCE_EXHAUSTED`). Request an increase early. Gemini works while you wait.

### 1. GCP side (Terraform)

```bash
cd terraform
cp terraform.tfvars.example terraform.tfvars   # set project, billing account, budget, your email
terraform init
terraform apply
```

Then create a key for the service account. This is done outside Terraform on purpose, so the private key never lands in the state file:

```bash
gcloud iam service-accounts keys create ../secrets/sa.json \
  --iam-account="$(terraform output -raw service_account_email)"
cd ..
```

### 2. Start LibreChat, Flowise and pgvector

```bash
cp .env.example .env
./scripts/gen-secrets.sh
# edit GOOGLE_MODELS in .env and the models in librechat.yaml to match what your project has enabled
docker compose up -d
```

- LibreChat: http://localhost:3080 (register the first user, then pick **Anthropic** or **Google** at the top)
- Flowise: http://localhost:3001 (then follow `docs/flowise-rag-flow.md`)

### 3. LangChain RAG script

```bash
cd langchain
python -m venv .venv && source .venv/bin/activate
pip install -r requirements.txt
gcloud auth application-default login
export GOOGLE_CLOUD_PROJECT=my-ai-sandbox-project
export PGVECTOR_PASSWORD=$(grep PGVECTOR_PASSWORD ../.env | cut -d= -f2)

python rag.py ingest
python rag.py ask "How do I fix certificate errors behind Zscaler?"
python rag.py ask --model claude "What must never be sent to a model?"
```

Each `ask` prints a JSON line to stderr with the model, input and output tokens, and latency. Send those lines to Loki or Cloud Logging to build a token-usage dashboard.

### 4. Claude Code on Vertex AI

See `claude-code/README.md`. Short version:

```bash
export CLAUDE_CODE_USE_VERTEX=1 CLOUD_ML_REGION=global ANTHROPIC_VERTEX_PROJECT_ID=my-ai-sandbox-project
claude   # then /status should show "Google Vertex AI"
```

## Security and cost choices

- **One narrow identity.** The service account has `roles/aiplatform.user` and nothing else. It can call models but cannot change the project.
- **No keys in Terraform state.** The key is created with `gcloud` and kept in a git-ignored folder. In production, use workload identity on Cloud Run or GKE and remove the key entirely.
- **Budget alerts.** Emails at 50%, 90% and 100% of actual spend, plus 100% of forecast spend.
- **Internal services stay internal.** MongoDB, Meilisearch and Flowise's database are not published to the host. pgvector is published on `127.0.0.1` only, for the local script.
- **Retrieved text is treated as data.** The RAG prompt wraps documents in a delimited block and tells the model to ignore instructions inside it, a first line of defense against indirect prompt injection.
- **Corporate proxies.** Behind Zscaler or another TLS-inspecting proxy, mount the corporate root CA and set `NODE_EXTRA_CA_CERTS` (commented lines in `docker-compose.yml`).
- **Cheaper models by default.** Gemini Flash is the default in the script and for LibreChat titles. Use Claude or Pro models when the task needs them.

## Hosting it on Cloud Run

`cloudrun/` deploys LibreChat and Flowise as Cloud Run services that scale to zero, with Cloud SQL (pgvector), MongoDB Atlas, Secret Manager, Cloud Storage volumes and IAP or IAM-only access. Flowise runs with no key at all, on its Cloud Run identity. See `cloudrun/README.md`.

## Next steps

- Replace LibreChat's key file with the Cloud Run service identity once LibreChat supports ADC for Vertex AI.
- Add a Grafana dashboard over the token-usage log lines.
- Add the RAG pipeline to CI with an evaluation step (fixed questions, expected sources).
