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

## Home startup

We load local favorites and history before exposing the signed-in screen.
Home reserves the hero height from its first frame. Its redacted caption,
loaded slides and retry state share that frame. Titles, metadata and plots
reserve two lines so rotating to a different movie cannot resize the header.
The height scales with the viewer's text size.

We resolve the optional sports and regional rows before exposing the shelf
order. Until then, Home shows noninteractive shelf placeholders. Catalog
placeholders include artwork and both caption lines, matching loaded cards.
Failed optional lookups omit their row. A failed hero keeps its reserved space
and offers retry while the library stays usable. Image arrival changes pixels,
not geometry. Root sign-in changes do not animate the entire descendant layout.
