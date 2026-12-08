# AMS Order Journey

The native iPhone, iPad and Mac app that grows out of the web app AMS PackTrack (1.0 to 1.16). It follows every order from the shop's mail to the day you decide to keep it or send it back. Your whole PackTrack history comes across.

- Version: 0.1
- Data: one file in the app's iCloud folder, merged between devices; safety copies every day.
- Words: `Core/Sources/JourneyCore/ChangeLog.swift` (What's new) and `Guide.swift` (How it works).
- Full specification: `Docs/SPEC.md`. The old app: `Docs/PACKTRACK-SPEC.md`.

## Build

```
xcodegen generate
open AMSOrderJourney.xcodeproj
```

## Tests

```
swift test --package-path Core
```

## Data

Invented data only. Nothing real is ever put in this repository. `-demo` starts the app with invented sample orders.
