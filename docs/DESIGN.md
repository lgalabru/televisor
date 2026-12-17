# Design

## Provider access failures

The Xtream client recognizes Cloudflare website restrictions separately from
connection failures. It inspects at most 16 KiB in 64 response chunks within
five seconds, only after an HTTP 403 with a Cloudflare server header.
Incomplete or unrecognized responses keep the generic HTTP status error.
The bridge carries a typed error to both Apple apps. They show a blocked-access
glyph and ask the viewer to contact their provider for a working server address.
Credentials remain saved so the viewer can retry when service returns.
See [the bridge contract](CONTRACTS.md#native-bridge-errors).
