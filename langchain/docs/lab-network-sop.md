# SOP: Developer tools failing behind the corporate proxy (sample document)

## Symptom
`git clone`, `npm install`, `pip install` or Claude Code fail with errors such as
"self-signed certificate in certificate chain" or "unable to get local issuer certificate".

## Cause
The corporate proxy (for example Zscaler) inspects TLS traffic and re-signs it with the
company's root CA. Tools that use their own certificate store do not trust that CA.

## Fix
1. Export the corporate root CA as `corp-root-ca.pem`.
2. Build a bundle: append it to the system CA bundle, do not replace the bundle.
3. Point each tool at the bundle:
   - Git: `git config --global http.sslCAInfo /path/to/bundle.pem`
   - npm: `npm config set cafile /path/to/bundle.pem`
   - Node-based tools (Claude Code, LibreChat, Flowise): `NODE_EXTRA_CA_CERTS=/path/to/corp-root-ca.pem`
   - Python: `REQUESTS_CA_BUNDLE=/path/to/bundle.pem`
   - WSL / Debian containers: copy to `/usr/local/share/ca-certificates/` and run `update-ca-certificates`
4. Never disable certificate verification as a workaround.
