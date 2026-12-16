# Phase 04 — Shift screen

- **Status:** done (see the status table in IMPLEMENTATION_PLAN.md; audited in docs/BUG_HUNT_REPORT.md)
- **Depends on:** 2, 8
- **Can run in parallel with:** 3, 6

## What
`ShiftScreen(args: ShiftArgs)` playing any `ShiftConfig` (campaign, special,
late rush): sprite loading, the board painter (3/4 oblique 2.5D, GDD §2.1,
§3.4), drawing and tap input, HUD strip, streak chip, tray strip, banners,
Break Room overlay, Receipt overlay, pause on lifecycle/back, recording the
result through `ProgressStore.recordShift`.

## Scope
1. `lib/game/sprites.dart` — loads all `assets/art` images once (cache).
2. `lib/game/board_painter.dart` — floor, objects (y-sorted), guests with
   order bubbles + patience rings (dashed < 50 %, "!" < 25 %), plates on
   counters with number tags, Juno (interpolated, flipped, apron sprite),
   Biscuit, Quick Cup, path (dotted teal), rush vignette.
3. `lib/game/board_input.dart` — screen→cell mapping, draw vs tap (12 dp).
4. `lib/screens/shift_screen.dart` + `lib/screens/shift/{hud.dart,tray_strip.dart,banners.dart,break_room.dart,receipt_view.dart}`.
5. Call `Sound` / haptic hooks at each event (the no-op stub; phase 9 fills
   them in) so phase 9 only implements, not re-wires.
6. Expose for phase 7: `ShiftView` widget taking an existing `ShiftEngine`
   plus `onEvent` callback and an optional `overlayBuilder`, so the tutorial
   reuses the board without the HUD rules.

## Out of scope
Hub/menus (6), tutorial script (7), audio implementation (9).

## Verify
Widget test: pump ShiftScreen with sitting 1, simulate a drag to the hatch,
advance time, see beans > 0. `flutter analyze` clean. Web preview screenshot.
