# Bug Hunt Report — Trayway — 16 December 2026

## Summary
Healthy. The engine, rules, saving and screens matched the GDD closely; the
hunt found 15 real bugs (no crashes in normal play), mostly around double
taps, the music across "Next sitting", and robustness to corrupt saved data.
All are fixed. `flutter analyze`: no errors or warnings (30 info notices, all
the Flutter 3.50 deprecation of the `package:flutter/material.dart` import,
which is still the supported import). `flutter test`: **155 passing** (146
before; 9 new tests).

Name check: no app called "Trayway" on Google Play (closest: "TrayAway Pro",
a Food & Drink utility). The game is an original draw-a-route waiter game and
does not recreate any specific existing game.

## Fixed
| Issue | Severity | Location | Fix |
|---|---|---|---|
| Music went silent after "Next sitting" (the replacing screen's `dispose` stopped the music the new screen had just started) | high | `lib/audio/sound.dart`, `lib/screens/shift_screen.dart` | Music is reference-counted; "Next sitting" now restarts on the same screen like "Again" |
| Double tap on Locker "Buy" could charge twice for one level (pocket written, await, then kit written); same for aprons | high | `lib/state/progress_store.dart` `buyUpgrade`/`buyApron`, `lib/screens/locker_screen.dart` | All writes start before the first await; one purchase at a time in the UI |
| Receipt / Break Room buttons could navigate twice; Night Service "Again"/"Start over" could spend two run seeds | high | `lib/screens/shift_screen.dart` | Single-exit `_leave()` with `_leaving` / `_restarting` guards |
| Corrupt or wrong-typed saved values (`as int?` on a string or double) could throw while reading bests, saucers, kit, tally or the daily best | medium | `lib/state/progress_store.dart` | `_asInt` helper; reads catch every error; pocket clamped ≥ 0 |
| Double tap on a hub ticket, Check Pad row, "Serve the board", Night picker or Staff Room line pushed the same screen twice; "Hand in apron" could open two dialogs | medium | `lib/widgets/paper.dart` (`isTopRoute`), `pass_screen`, `check_pad_screen`, `daily_board_screen`, `night_service_screen`, `staff_room_screen` | Navigate only while the screen is the top route |
| Double tap on "Keep my apron" / "Hand it in" also popped the Staff Room | medium | `staff_room_screen.dart` `_NoticeDialog` | Dialog closes once |
| Two quick music starts could create two looping players (one orphaned, unstoppable) | medium | `lib/audio/sound.dart` | Loop players created once |
| Music pause awaited each loop in turn; a fast resume could leave one loop wrong | low | `lib/audio/sound.dart` | Both pauses sent together |
| `startMusic` didn't cancel a running Tour Bus crossfade timer | low | `lib/audio/sound.dart` | Timer cancelled, volumes reapplied |
| One missing/corrupt sprite stopped the whole board from starting | low | `lib/game/sprites.dart` | Per-image try/catch; painter fallbacks draw instead |
| Unbounded `TextPainter` cache; board `CustomPaint` without a RepaintBoundary | low | `lib/game/board_painter.dart`, `lib/game/shift_view.dart` | Cache capped at 256 and disposed; RepaintBoundary added |
| Turning Sound effects off still played a tap | low | `staff_room_screen.dart` | Extra sound/haptic removed |
| Privacy note said Hand in apron deletes "for good" though the switches survive | low | `privacy_screen.dart` | Reworded to match GDD §8 |
| MiniStamp press animation ignored reduce motion | low | `lib/widgets/tickets.dart` | Zero duration under reduce motion |
| Screen-reader Buy label used the banned word "level" | low | `locker_screen.dart` | "Lv 2" |

## Open / needs a decision
| Issue | Why not fixed | Suggested fix |
|---|---|---|
| The Daily Board's sitting can change during the day if you open a new sitting (GDD §7.1 picks from 1..`tw_unlocked`, read live) | Fixing it means a new saved key, which changes GDD §8 | Save the day's pick (`tw_daily_pick` = {day, sitting, twist}) the first time the board is shown each day |
| Double tap on a Back tab can pop two screens | Standard Flutter behaviour; would need a navigator-level change | Leave; harmless (lands on the Pass at worst) |
| System back on a campaign Receipt goes to the Pass, not the Check Pad | GDD §4 is ambiguous | Leave, or route to the Check Pad if you prefer |
| The game ships two music loops and a Music switch | Documented in the GDD and wired in; the newer game-make rule is "sound effects only" | Keep for this game, or remove music in a later update |
| The 260 ms bean/tray/receipt count-up hops finish after Pause | Cosmetic only; board, clock, bus and cup freeze correctly | Leave |

## Verification
- flutter analyze: 0 errors, 0 warnings (30 info: `material.dart` import deprecation)
- flutter test: 155 passing, including every screen at 360×640 and 430×930,
  double-tap guards, background → pause, system back → Break Room, music
  start/stop pairing, corrupt-save reads
- Manual checks (web release build, 390×844): First Day steps 1–3 (drawing and
  tap-to-walk), Skip, the Pass, Bakery Corner Check Pad, sitting No. 1 (serving,
  beans, Pause freezes the clock at 0:51, Back to the floor, 3 huffs → "Closed
  early" Receipt with the First Plate sachet), To the Pass, Staff Room, Privacy
  note
- Not checked: no Android phone or emulator was connected, so the back
  gesture, vibration, leave-and-return and orientation lock on a device are
  left for the closed test.
