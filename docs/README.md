# Trayway

**Draw the waiter's route across a busy rooftop café and serve every table before patience runs out.**

Package `com.saucerline.trot` · Dart package `trayway` · Flutter 3.50.3 (stable; built with 3.47.9, upgraded at launch).

## Design pillars
1. **One gesture, real skill** — drawing a smart line is the whole game.
2. **A rush every minute** — Hot Streak, the Tour Bus and the Quick Cup in every sitting.
3. **Reasons to come back** — The Daily Board and Regulars, Night Service bests, Locker kit, 18 Sugar Sachets.
4. **Café paper goods** — everything is a printed ticket, pad, receipt or sachet.

## Docs
- [GDD.md](GDD.md) — rules, screens, flow, content, ramp, retention, saved data, copy sheet
- [DESIGN_LANGUAGE.md](DESIGN_LANGUAGE.md) — palette, type, layout, motion, art and sound
- [IMPLEMENTATION_PLAN.md](IMPLEMENTATION_PLAN.md) and [phases/](phases/) — build plan and status
- [COMPLIANCE.md](COMPLIANCE.md) — the 14 Play questions, with audit evidence
- [BUG_HUNT_REPORT.md](BUG_HUNT_REPORT.md) — launch bug hunt, fixes and open items
- [PRIVACY_POLICY.md](PRIVACY_POLICY.md) — website privacy policy (traywaymali.com.ng/privacy-policy/)
- [TERMS_OF_USE.md](TERMS_OF_USE.md) — Terms of Use (traywaymali.com.ng/terms-of-use/)
- [CI.md](CI.md) — signed APK/AAB build on GitHub Actions, keystore and secrets
- [prototype/shift_sim.py](prototype/shift_sim.py) — rules prototype and bots
- [../PRODUCT.md](../PRODUCT.md) — product summary

## Code map
- `lib/engine/` pure-Dart rules, pathing, bots
- `lib/data/` layouts, terraces, 43 sittings, saucer targets, Locker items, sachets
- `lib/state/` settings and progress stores, The Daily Board
- `lib/game/` sprites, board painter, input
- `lib/screens/` every screen; `lib/widgets/` shared paper widgets
- `lib/audio/` sound and music
- `tool/` art, sound, icon, store art and target generators
- `scripts/` upload-keystore generator (PowerShell and bash)
- `.github/workflows/android-release.yml` signed release build
