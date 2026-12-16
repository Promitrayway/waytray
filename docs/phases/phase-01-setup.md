# Phase 01 — Setup and shell

- **Status:** done — shell, data and stubs written; analyze + smoke tests pass
- **Depends on:** none
- **Can run in parallel with:** none

## What
Flutter project `trayway` (applicationId `com.saucerline.trot`), Android files
matched to the fresh template, bundled Bricolage Grotesque, theme, routes,
`AppScope`, settings store, shared paper widgets, full data files (layouts,
terraces, Locker items, sachets) and **stubs with final public APIs** for the
engine, shift data, progress store, daily special and sound.

## Why now
Every other phase codes against these names; fixing them first lets waves run
in parallel without collisions.

## Scope (build only this)
1. `flutter create --org com.saucerline --project-name trayway`, set
   applicationId/namespace `com.saucerline.trot`, label "Trayway", portrait
   lock, `debugShowCheckedModeBanner: false`.
2. Fonts under `assets/fonts/` + `OFL.txt`; `LicenseRegistry.addLicense`.
3. `lib/theme/` palette + text styles exactly per DESIGN_LANGUAGE.
4. `lib/routes.dart` names and arg classes; `lib/app.dart` routes to
   placeholder screens.
5. Stubs: `lib/engine/*`, `lib/data/shifts.dart`, `lib/data/shift_targets.dart`,
   `lib/state/progress_store.dart`, `lib/state/daily.dart`, `lib/audio/sound.dart`.
6. `flutter analyze` clean, default test replaced by a smoke test.

## Out of scope
Game logic, real screens, art.

## References
- docs/GDD.md §2, §3, §8 · docs/DESIGN_LANGUAGE.md (palette, type) · docs/COMPLIANCE.md

## Verify
`flutter analyze` → No issues; `flutter test` passes.

## On completion
Status done + notes; update the plan's status row.
