# Phase 09 — Juice

- **Status:** done (see the status table in IMPLEMENTATION_PLAN.md; audited in docs/BUG_HUNT_REPORT.md)
- **Depends on:** 4, 6, 7
- **Can run in parallel with:** none

## What
Implement `lib/audio/sound.dart` with `audioplayers` (respecting settings),
music start/stop/rush crossfade, haptics (`HapticFeedback.lightImpact` on
pickup/deliver, `mediumImpact` on huff, `selectionClick` on UI) when
Vibration is on, and the motion list of DESIGN_LANGUAGE on every screen with
reduce motion (setting OR `MediaQuery.disableAnimations`).

## Verify
Analyze + all tests pass; web preview check of the motion moments.
