# ControlBar

A public, reusable SwiftUI package: a movable group of controls that snaps to its container's edges. `README.md` covers usage.

## Contracts to keep

- **Reusable:** no dependency on any app, and no app-specific terms. Keep the public API small and documented.
- **Stable identity:** `ControlBarItem` identifiers must stay stable, so animation and view identity survive movement and layout changes.
- **Gestures:** interactive child controls receive their own gestures. A drag that begins on one must not drag the bar.
- **Placement:** keep the eight edge positions, orientation-specific item order, safe-area clearance, corner-occlusion handling and finger-anchor behavior, unless a change is specifically about one of them.
- **Look:** keep the Liquid Glass presentation and matched-geometry transitions.

## Working here

- Swift 6.4, Xcode 27.1 or later; iOS, macOS and visionOS 26. Use current SwiftUI APIs.
- Swift concurrency over Combine. 4-space indentation, small types and functions, and comments only for non-obvious behavior.
- Keep changes small. A change to the public API needs a README update.
- Before finishing, run the package tests, build for iOS and macOS, and check in `SampleApp`: each edge, different container shapes, safe areas, interactive and non-interactive items, and repeated horizontal-to-vertical crossings. Those crossings are a subtle, intentional part of the layout logic.
- Don't commit, push or tag unless asked.
