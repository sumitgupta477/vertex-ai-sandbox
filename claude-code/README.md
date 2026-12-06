# Claude Code on Vertex AI

Point Claude Code at Claude in **your** GCP project instead of Anthropic's public API. Model calls are then billed to the project, covered by its budget alert and limited by its Vertex AI quotas.

## Option A: the built-in wizard

```bash
gcloud auth application-default login
claude            # choose "3rd-party platform" -> "Google Vertex AI"
```

The wizard asks for project and region, checks which Claude models the project can call, and saves the settings. Run `/setup-vertex` later to change them.

## Option B: environment variables (scripted / team rollout)

```bash
gcloud auth application-default login
export CLAUDE_CODE_USE_VERTEX=1
export CLOUD_ML_REGION=global
export ANTHROPIC_VERTEX_PROJECT_ID=my-ai-sandbox-project
export ANTHROPIC_MODEL=claude-sonnet-5        # pin a model so everyone gets the same one
claude
```

Or copy `settings.example.json` into `~/.claude/settings.json` and edit the project ID.

## Check it worked

Inside Claude Code, run `/status`. The `API provider` line should say `Google Vertex AI`, with your project and region.

## Permissions

The Google account (or service account) needs `roles/aiplatform.user`. The Terraform in this repo grants it to every address in `developer_emails`.

## Common errors

| Error | Usual cause |
| --- | --- |
| `Could not load the default credentials` | Run `gcloud auth application-default login`, or set `GOOGLE_APPLICATION_CREDENTIALS` |
| `404 model not found` | Model not enabled in Model Garden, or not served in that region. Newer Claude models need `global`, `us` or `eu` |
| `429 RESOURCE_EXHAUSTED` | Quota hit. Read which quota (requests, input tokens, output tokens) and which model and region, then request an increase |
| `self-signed certificate in certificate chain` | TLS-inspecting proxy. Set `NODE_EXTRA_CA_CERTS` to the corporate root CA |
