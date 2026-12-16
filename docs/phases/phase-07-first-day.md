# Phase 07 — First Day

- **Status:** done (see the status table in IMPLEMENTATION_PLAN.md; audited in docs/BUG_HUNT_REPORT.md)
- **Depends on:** 4
- **Can run in parallel with:** none

## What
`FirstDayScreen`: the 6-step interactive tutorial of GDD §3.7 on a
`ShiftEngine` in `ShiftMode.tutorial` with `bakery_a` (2 tables;
`patienceDrains = false`, ring drain in step 5 is display-only), shown via
phase 4's `ShiftView`, with a ghost-finger hint and printed step cards.
Step conditions exactly as GDD §3.7 (including the one repeat in step 4 and
"Skip First Day"). Both end buttons and the skip link call
`markFirstDayDone`; ends with Serve sitting 1 / Back to the Pass.

## Verify
Widget test drives all six steps; analyze clean.
