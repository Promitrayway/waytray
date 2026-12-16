# Phase 02 — Engine and bots

- **Status:** done
- **Depends on:** 1
- **Can run in parallel with:** 5, 8

## What
The whole shift rule set in pure Dart (no Flutter imports) in `lib/engine/`,
filling in the stub APIs written by phase 1 without renaming anything:
`Rng` (mulberry32), `Layout.parse`, BFS routing, `ShiftEngine` (fixed 0.05 s
tick, arrivals, cooking, pickup, delivery, beans, Hot Streak, huffs, Lunch
Bell windows, Biscuit, Quick Cup, puddles, VIP, dessert bar, upgrades,
endless Night Service ramp, tutorial hooks) emitting `ShiftEvent`s, and the
human-limited `Bot` (casual and skilled) from `docs/prototype/shift_sim.py`.

## Why now
Shift data (3), the shift screen (4) and the tutorial (7) all run on it.

## Scope (build only this)
1. Port the prototype rules exactly (GDD §2.2–2.4, §10). RNG draw order per
   tick: arrival (table pick, VIP roll, dessert roll, dish roll, gap roll),
   cat hop, Quick Cup cell. Night Service ramp (GDD §3.11) and multiple bell
   times (`rushAt` list, each window 12 s).
2. Path API: `extendPath` (finger cell → append with BFS gap fill, ignore
   blocked, cap 40), `routeTo(target)` (to a cell next to a blocked target,
   or to a floor cell), `setPath`.
3. Tutorial hooks (`ShiftMode.tutorial`): no auto arrivals, no patience drain,
   no timer; `spawnGuest(tableNumber, {plateReady})`.
4. `Bot` + `simulate(config, skilled, seed)`.
5. Tests `test/engine_test.dart`, `test/bot_test.dart`: RNG matches the
   prototype's first 5 values for seed 1; pickup/delivery/tip/streak/huff/
   bell/cat/cup/puddle/VIP/dessert each unit-tested on tiny layouts;
   pause = no advance; determinism (same seed → same result); bot on
   bakery_a shift-1 dials serves within ±10 % of the prototype (run the
   prototype for the number and hard-code it with a comment).

## Out of scope
UI, data tables (phase 3), saving.

## References
- docs/GDD.md §2, §3.11, §6, §10 · docs/prototype/shift_sim.py

## Verify
`flutter test test/engine_test.dart test/bot_test.dart` passes;
`flutter analyze` clean.

## On completion
Report the final public API (signatures) and any rule decisions.
