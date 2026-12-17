# Changelog

## 0.6.0

- Redesigned the panel as a translucent macOS Control Center popover with capsule sliders, display pills at the top, a 2×2 tile grid (Scale, Color and HDR, Arrangement, Profiles), a live Sound card, and drill-down subviews with `Esc` navigation.
- Added drag-to-arrange on the layout map so secondary displays snap to the left, right, top, or bottom edge of the main display with a 20-second rollback preview.
- Unified persisted per-display settings and identity migration into `StoredDisplaySettings`. Manual panel size overrides now follow UUID and serial number changes, and CLI commands read stored settings directly.
- Fixed stale Controls data after sleep, wake, display disconnects, and reopening the panel.
- Added **Забыть HDR** (Forget HDR) to clear a saved HDR state, instant release-commit for the system volume slider, and case-insensitive `X`/`Х` resolution search.
- Moved DDC/CI I2C reads and writes onto a dedicated serial `DispatchQueue` instead of blocking Swift's cooperative thread pool.
- Removed the 3-second settle wait in the HDR brightness wizard when HDR is already active, and added a 10-second timeout when quitting during HDR tuning.
- Upgraded Picture in Picture to 60 fps with a live **Курсор** (Cursor) toggle.
- Added `--brightness [1..100] [--display "Name"]` and `--version` CLI flags, and fixed a double period in `--report`.
- Remembered main display and arrangement per set of physical displays, HDR brightness wizard with contrast lock while HDR is on, persisted HDR preference, serial-number migration, inferred panel size, permanent macOS mode save, and 10-second post-connection verification.
- Verified live on Apple M4 with macOS 27.2.1 (HP 27f over DDC/CI and built-in Retina display): unit tests, release DMG build, `/Applications/BestDisplay.app` installation, CLI `--report`/`--brightness`/`--version`, and GUI inspection across all views.

## 0.5.1

- App icon, MIT license, and CI on GitHub Actions that runs the tests and a full build on `macos-26`.
- Fixed a Swift 6.1-6.3 compiler crash in IRGen. `Binding(get:set:)` received references to the `@MainActor` methods `setHDR` and `setLogin` instead of closures.
- Split an expression in the layout map so it stays under the type checker's limit.
- Added unit tests in `Scripts/test.sh`.
- HDMI-CEC caches the adapter list for 15 seconds, so commands go out faster.
- Split `DisplayManager`. `ScreenDimmer`, `Placement`, and the extensions for DDC brightness and the report now live in separate files.
- The remembered mode is saved through the shared `persist` helper. The report no longer shows a stale version.

## Hardware test for 0.4.0

On an HP 27f and the built-in Retina display, the tests covered rotation rollback, restoring orientation after an outside change, mirroring protection in both directions, writing a generated ICC profile, reading and resetting the HP's modified color table, and copying hardware brightness from the HP to the Retina display. Each test returned the original modes, layout, brightness and ICC profile.

## Hardware test for 0.5.0

On a MacBook Air M4, the built-in Retina display reached 2× active EDR headroom in the test window at 40% brightness. At the starting brightness of 100%, macOS reported 1× in this test. The starting brightness was restored afterward. The HP 27f runs in SDR, and in this setup external HDR switching and XDR profile selection are unavailable. Software volume was tested on the built-in speakers, and the original system output was kept. HDMI-CEC commands were tested against a libCEC test client. Testing on a TV needs a USB-CEC adapter.
