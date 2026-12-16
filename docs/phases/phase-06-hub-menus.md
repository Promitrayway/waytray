# Phase 06 — Hub and menus

- **Status:** done (see the status table in IMPLEMENTATION_PLAN.md; audited in docs/BUG_HUNT_REPORT.md)
- **Depends on:** 5, 8
- **Can run in parallel with:** 3, 4

## What
Every non-shift screen from GDD §3.1–3.3 and §3.8–3.14, styled per
DESIGN_LANGUAGE: Splash, The Pass, Check Pad, Locker, Sachet Tin (stats +
sachets), The Daily Board, Night Service picker, Staff Room, Privacy note, Hand in
apron dialog. Navigation per GDD §4 (first launch → First Day).

## Scope
- One file per screen (placeholders exist). Use `lib/widgets/paper.dart`
  components; extend them only by adding new widgets in your screen files.
- Privacy note text written fresh from `templates/IN_APP_PRIVACY.template.md`
  facts (offline, nothing collected, local progress list, reset path "Staff
  Room → Hand in apron", contact via the Google Play listing; no developer
  name, email, website, ads or purchases).
- Narrow-phone behaviour (rail scrolls), Semantics labels on every scene
  object, 48 dp targets.

## Out of scope
Shift screen, tutorial, audio.

## Verify
Analyze clean; a widget test pumps the Pass and navigates to every screen
and back; web preview at 360×640 and 430×930 without overflow.
