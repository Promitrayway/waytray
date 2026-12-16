# Phase 10 — Whole-game tests and fixes

- **Status:** done (see the status table in IMPLEMENTATION_PLAN.md; audited in docs/BUG_HUNT_REPORT.md)
- **Depends on:** all
- **Can run in parallel with:** none

## What
`test/widget_flow_test.dart`: splash → First Day → sitting 1 → receipt →
Pass → Check Pad → Locker buy → Staff Room reset. Read the whole codebase
for seams (routes, shared state, naming), fix them, play it in the web preview.

## Verify
`flutter analyze` clean, `flutter test` all green.
