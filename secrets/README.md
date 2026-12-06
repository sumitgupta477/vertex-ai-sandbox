# secrets/

Put the Vertex AI service account key here as `sa.json`. Everything in this folder except this README is git-ignored.

```bash
gcloud iam service-accounts keys create secrets/sa.json \
  --iam-account="$(terraform -chdir=terraform output -raw service_account_email)"
```

Optional: if you are behind a TLS-inspecting proxy such as Zscaler, put the corporate root CA here as `corp-root-ca.pem` and uncomment the `NODE_EXTRA_CA_CERTS` lines in `docker-compose.yml`.
