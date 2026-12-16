# Phase 05 — Progress and retention

- **Status:** done
- **Depends on:** 1
- **Can run in parallel with:** 2, 8

## What
Fill in `ProgressStore` and `lib/state/daily.dart` (stubs from phase 1,
names unchanged): every saved key of GDD §8, `recordShift` returning a
`RecordOutcome`; the Daily Board day is taken from the run config
(`(seed − 11) / 31`, fixed when the run started) (saucers, new best, unlocked next, new sachets, special bonus,
regulars), Locker buy/wear, sachets evaluation (GDD §7.3), stats, Today's
Special generation (GDD §7.1, deterministic from the date and the opened
shifts), Regulars streak, Night Service bests and run counter, reset.

## Scope
1. `progress_store.dart` with an injectable clock for tests.
2. `daily.dart`: `DailySpecial specialFor(int dayKey, int unlocked)` returning a
   `ShiftConfig` modified by the twist (GDD §7.1: pick RNG, run seed, twists).
   `kShifts` is real data already; targets are placeholders until phase 3,
   so tests must read targets through `targetsFor` rather than hard-code them.
3. `test/progress_test.dart` with `SharedPreferences.setMockInitialValues`:
   saucers keep the best, unlock order, wallet/lifetime, buy rules and
   prices, each pin condition, Regulars across consecutive/missed days,
   special +100 once a day, reset keeps settings.

## Out of scope
Screens.

## Verify
`flutter test test/progress_test.dart` passes; analyze clean.
