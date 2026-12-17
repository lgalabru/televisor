# Architecture decision records

One file per decision a newcomer would question: a choice between real
alternatives, a reversal, a study that changed a choice. Records are
never rewritten; a new one supersedes an old one.

```
# ADR NNNN: <the decision, as a sentence>

Status: proposed | accepted (YYYY-MM-DD) | superseded by NNNN | rejected

## Context       what was true, what we knew, what forced a choice
## Decision      what we do, present tense
## Consequences  what it costs, rules out, makes easy
## Possible future improvements   optional
## References    optional
```

| ADR | Decision | Status |
|---|---|---|
| [0001](0001-remux-matroska-to-hls-on-device.md) | Play Matroska in the system player by remuxing it to HLS on the device | accepted |
| [0002](0002-mac-app-shares-the-swiftui-tree.md) | Build the Mac app from the same SwiftUI tree as the iPhone and Apple TV apps | accepted |
