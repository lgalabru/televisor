# ADR 0002: Build the Mac app from the same SwiftUI tree as the iPhone and Apple TV apps

Status: accepted (2026-12-16)

## Context

The iPhone and Apple TV apps compile one SwiftUI tree, `apps/shared`, with
a thin per-platform shell (`RootView`, `LiveView`) in `apps/ios` and
`apps/tvos`. A Mac app could be that tree again, a Mac Catalyst build of
the iPhone app, or a separate AppKit app.

Catalyst would bring the iPhone's touch metrics and its UIKit player to the
Mac, and a separate app would duplicate every screen. The shared tree was
nearly AppKit-free already: only artwork decoding (`UIImage`), the two
players' views (`AVPlayerViewController`, VLC's `UIView`) and tvOS's focus
highlight were UIKit-specific.

## Decision

`apps/macos` is a native macOS target over the same `apps/shared` tree,
built like the others: the Rust core through `apps/scripts/build-core.sh`
(`aarch64-apple-darwin`), VLCKit's macOS build fetched by
`apps/scripts/fetch-vlckit.sh`, icons from `apps/branding/make-icons.swift`.

- `apps/shared/Core/Platform.swift` names the image and view types for
  AppKit and UIKit; everything else stays SwiftUI.
- The system player is `AVPlayerView` with floating controls and Picture in
  Picture. Players play inside the window, laid over the sidebar, not in a
  separate window; the window goes full screen as a whole. Picture in
  Picture keeps the player view in the window, hidden, since AVKit needs it.
- Focus effects become pointer effects: cards lift under the pointer
  (`cardHighlight()`), guide rows light up, and shelves show page arrows on
  hover, because a mouse wheel cannot scroll a row sideways.
- Mac conventions replace TV ones: one `Window` scene, Settings in its own
  window (⌘,), and menu commands for screens (⌘1 to ⌘4, ⌘F), playback
  (Space, arrow keys and Esc while the player is up, ⌘. to stop) and Refresh
  Library (⌘R).
- Live TV puts sources, channels and a docked player side by side, the
  unfolded iPhone's layout; `PlayerStage` is now shared by both.
- The app is sandboxed with network client and server entitlements; the
  server one is for the remuxer's loopback HLS server. Favorites and history
  live in Application Support, since the Mac, unlike tvOS, has durable
  storage; catalogs and artwork stay in Caches.

## Consequences

A screen added to `apps/shared` appears on all three platforms; its layout
constants come from `Theme`, which now has Mac sizes. Platform conditions
are `#if os(...)` in the shared files. Each needs a reason in a comment and
should be kept to view-level differences. All three projects build with
warnings as errors and must keep doing so.

The Mac build is arm64 only, like the other targets' Rust slices. The Mac's
floating controls show no title or artwork; the app draws its own title
bar over the system player instead.
