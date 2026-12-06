# Build a RAG chatflow in Flowise (Vertex AI + pgvector)

Flowise is a drag-and-drop builder for LangChain flows. This guide builds the same RAG pipeline as `langchain/rag.py`, without code.

Open http://localhost:3001 and create the admin account on first visit.

## 1. Credentials

None needed. The container sets `GOOGLE_APPLICATION_CREDENTIALS=/secrets/sa.json`, and the Vertex AI nodes fall back to those Application Default Credentials when no credential is selected.

## 2. Build the flow

Create a new **Chatflow** and add these nodes (use the search box on the left):

| Node | Settings |
| --- | --- |
| **Folder with Files** (document loader) | Point it at uploaded files, or use **Text File** and upload `langchain/docs/*.md` |
| **Recursive Character Text Splitter** | Chunk size 800, overlap 100 |
| **GoogleVertexAI Embeddings** | Model `text-embedding-005`, region `us-central1` |
| **Postgres** (vector store) | Host `pgvector`, port `5432`, database `vectors`, user `sandbox`, password = `PGVECTOR_PASSWORD` from `.env`, table `flowise_docs` |
| **ChatGoogleVertexAI** | Model `gemini-2.5-flash` (or another model enabled in your project), region `global` |
| **Conversational Retrieval QA Chain** | Connect the chat model and the vector store retriever |

Wire them: loader -> splitter -> vector store; embeddings -> vector store; vector store (retriever) + chat model -> QA chain.

## 3. Load and test

1. Click **Upsert** (the database icon) to embed the documents into pgvector.
2. Open the chat panel and ask: *"What should I never send to a model?"*
3. The answer should come from `ai-usage-policy.md`.

## 4. Export it

Use **Export Chatflow** and save the JSON as `docs/flowise-rag-chatflow.json` so the flow is versioned with the repo.

## Why this matters

Engineers who don't write code can build their own RAG assistants on approved models, while the platform team controls the credentials, the models, the vector store and the budget.
