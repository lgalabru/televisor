# Contracts

## Native bridge errors

`error.kind` adds `provider_blocked` for an HTTP 403 response served by
Cloudflare whose bounded body identifies a website restriction for Terms
of Service violations. `error.message` is fixed text. It includes no response
body, domain, account data or request URL. Other 403 responses remain `server`.
