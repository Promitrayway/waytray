# Trayway — Game Design Document

## 1. Concept and loop

You are **Juno**, the only waiter on a busy rooftop café. Guests sit down and
order; their plates come up at the **hatch**; you carry them to the tables
before the guests' patience runs out. You move Juno by **drawing a line**
across the terrace with one finger (or by tapping a table or the hatch to
walk there). A good line sweeps past the hatch and two tables in one go,
dodges Biscuit the café cat and skips the puddles.

Loop: **The Pass** (hub, a kitchen ticket rail) → pull a terrace ticket →
pick a sitting on the **Check Pad** → play the **sitting** (60–90 s) → the
**Receipt** counts the **beans** guests left you and stamps 0–3 **saucers**
→ spend beans in the **Locker** → next sitting. Daily: **The Daily Board**
keeps your **Regulars** streak. Any time after Bakery Corner: **Night
Service**, an endless sitting under the string lights for a best score.

Every sitting has three moments of excitement: the **Hot Streak** (fast
deliveries multiply beans), the **Tour Bus** (12 seconds of double guests and
double beans) and a **Quick Cup** to grab (Juno runs faster).

**On-screen names (plain first, about 80/20).** This document uses the
café's design shorthand; the player sees plain names:

| Design shorthand | On screen |
|---|---|
| sitting | **Level** (Level 1 … Level 43) |
| terrace | **Chapter** (the four keep their names: Bakery Corner, Fountain Court, Rain Garden, Harbor Deck) |
| saucers | **Stars** (drawn as saucers) |
| The Pass | **Home** |
| Check Pad | the chapter's level list |
| Receipt | the results screen (Level complete! / Level failed / Time's up) |
| Break Room | **Paused** (Resume · Restart · Quit Level) |
| Locker / Kit | **Shop** / **Upgrades** |
| Sugar Sachets / Sachet Tin / Tally | **Achievements** (tabs Awards · Stats) |
| Staff Room / Hand in apron | **Settings** / **Reset Progress** |
| First Day | **Tutorial** |
| The Daily Board / Regulars | **Daily Challenge** / daily **streak** |
| huffs | **upset guests** |

Theme words kept on screen, for flavour: **beans** (currency), **Night
Service**, **Hot Streak**, **Tour Bus**, **Quick Cup**, Juno, Biscuit, the
chapter names, the achievement and apron names.

## 2. How it plays

### 2.1 The terrace
- Grid **7 columns × 10 rows**, drawn in a 3/4 oblique (2.5D) view: tiles are
  rectangles 1 : 0.86 high, objects stand up from their tile (up to 0.6 tile
  above it) with a soft ink shadow. (Chosen over true isometric because a
  7-wide diamond grid is too wide for a portrait phone; oblique keeps tiles
  big and hit-testing simple.)
- Cell kinds: floor `.`, planter `#` (blocked), kitchen hatch `H` (blocked),
  dessert bar `D` (blocked, Harbor Deck only), table `T` (blocked), puddle `~`
  (floor), Juno's start `S` (floor).
- Tables are numbered 1…n in reading order (row by row, left to right). A
  sitting uses only its first `tables` tables; the rest are drawn with a
  folded "Reserved" card and never get guests. A sitting never asks for more
  tables than its layout has (tested).
- Layouts (8, two per terrace) are listed exactly in §6.3.

### 2.2 Moving Juno
- **Draw:** touch down anywhere on the terrace and drag. The path starts at
  `pathOrigin` = the cell Juno is stepping into, or Juno's cell when idle. Each
  cell the finger enters is appended if it is walkable and next to the path's
  last cell; if it is walkable but not next to it, the gap is filled with the
  shortest walkable route (BFS); a blocked cell adds nothing. Lifting the
  finger keeps the path. A new drag replaces the rest of the old path. Max
  path length 40 cells (extra cells are ignored).
- **Tap:** a touch that moves < 12 dp. Taps resolve to the cell under the
  finger; a tap within 0.75 tile of a table, the hatch or the dessert bar
  centre counts as that object (so the target is ≥ 48 dp even when tiles are
  smaller). Tap on table/hatch/bar → BFS to the nearest walkable cell next to
  it. Tap on floor → BFS to it. Tap on a planter → nothing.
- Juno walks at **3.0 cells/s** × Sneakers (+10 % per level). The speed is
  decided by the cell Juno is **leaving**: ×0.5 when it is a puddle. ×1.5
  while a Quick Cup is active (multiplies with the puddle).
- **Biscuit the cat** (Fountain Court onward) starts on a random reachable
  floor cell (not Juno's) and every 1.5 s hops to a random walkable neighbour
  that isn't Juno's cell. If Juno's next step is Biscuit's cell, Juno stops for
  **1.0 s** ("mrrp!"), Biscuit's hop timer is set to 0 so she hops away on the
  next tick, then Juno continues.

### 2.3 Guests, plates, beans
- **Arrivals:** one clock per terrace. First guest at 1.0 s. When the clock is
  due: if a table among the sitting's tables is free, pick one at random and
  seat a guest; then (always) schedule the next arrival
  `arrive × (0.75 + 0.5 × rnd)` seconds later (`arrive` halved during the
  Tour Bus).
- A guest orders at once (bubble with the dish icon and the table number) and
  has `patience × charm` seconds (Bell Charm +10 % per level), × 0.7 for a
  **VIP**. The dish (one of 6, random, cosmetic) is cooked for **3.0 s**; then
  its plate appears on the hatch counter, or — on Harbor Deck, for 25 % of
  orders (desserts) — on the dessert bar, tagged with the table number.
- **Pick up:** whenever Juno stands on a cell orthogonally next to the hatch
  (or the dessert bar), all ready plates there move onto the tray, oldest
  first, up to the **tray capacity** (2; Wide Tray: 3, then 4).
- **Deliver:** whenever Juno stands next to a table whose plate is on the
  tray, it is served. Several deliveries can happen from one cell. Pick-ups
  and deliveries are checked after every step and once per tick.
- **Beans** for a delivery = `roundHalfUp((10 + roundHalfUp(10 × patienceLeft
  / patience)) × streakMult × (2 if VIP) × (2 during the Tour Bus))`.
- **Hot Streak:** a delivery within **4.0 s** of the previous delivery adds 1;
  otherwise the streak restarts at 1. `streakMult = min(2.0, 1 + 0.25 ×
  (streak − 1))`. A huff sets the streak to 0.
- After being served a guest eats for 5.0 s, then leaves; the table is free.
- **Huff:** a guest whose patience runs out huffs off (a "hmph" puff cloud and
  a crossed-out ticket; nobody is angry or hurt). Their plate is removed from
  the counters and the tray; the table is free at once. **3 huffs close the
  sitting early.**
- **Tour Bus:** from Bakery sitting 3 onward a tour bus pulls up at
  roundHalfUp(length × 0.55) s and for **12 s**: arrivals twice as fast, beans
  ×2, a tomato banner "TOUR BUS!" with a little bus, and the music's brighter
  layer.
- **Quick Cup** (Fountain Court sitting 14 onward): from 18 s a coffee cup
  appears on a random reachable floor cell (not Juno's, not Biscuit's).
  Walking onto it gives **6 s** of ×1.5 speed. The next cup appears 20 s after
  one is taken.
- **Random draws:** one mulberry32 RNG per run, seeded with the config seed.
  Order: at start, Biscuit's cell (if `cat`). Every tick, in this order: (1)
  if the arrival clock is due — table pick (only if a table is free), VIP roll
  (only if `vip > 0` and a guest was seated), dessert roll (only if the layout
  has a dessert bar and a guest was seated), dish roll (only if a guest was
  seated), then the gap roll; (2) Biscuit's hop, when her timer fires and she
  has somewhere to go; (3) the Quick Cup cell, when one is due.
- **Rounding:** every rounding in this document is round-half-up
  (`(x + 0.5).floor()`); the prototype uses the same.
- Simulation steps at a fixed **0.05 s** tick; rendering interpolates Juno's
  position between cells.

### 2.4 Win, lose and saucers
- A sitting lasts `length` seconds. It ends at the timer or at the third huff.
- **Win:** the timer ran out with fewer than 3 huffs and beans ≥ the
  1-saucer target. Saucers: 1 / 2 / 3 at the sitting's three targets (§6.4).
- **Lose:** closed early (3 huffs) or short of the 1-saucer target. Beans
  earned are still added to the pocket (a lost sitting is never worthless).
- Winning sitting *n* opens sitting *n + 1* (`tw_unlocked` = max(unlocked,
  n + 1), capped at 43); winning a terrace's last sitting opens the next
  terrace. After sitting 43 is won `tw_unlocked` stays 43.

### 2.5 Pause and resume
- The pause button (HUD) or the system back gesture opens the **Break Room**
  overlay. The simulation, the sitting timer, the Tour Bus, the Quick Cup
  timer and all animations freeze; music ducks to 30 %. Back while the Break
  Room is open = "Back to the floor".
- When the app goes to the background (`AppLifecycleState.inactive/paused`)
  the sitting pauses and stays paused on return.
- Resume restores exactly the frozen state (the engine holds all state; the
  ticker restarts with a zero delta, so there is no time jump).
- Nothing mid-sitting is saved: leaving ("Clock out") discards the run.

## 3. Screens

Visual language: café paper goods printed in two spot inks (see
DESIGN_LANGUAGE.md). Every screen is a piece of café paper: a ticket, a check
pad, a receipt, a sugar sachet, a napkin.

### 3.1 Splash — "Opening the shutters"
Cream paper. The Trayway wordmark is printed in two passes: the teal pass
slides in from 6 dp off-register and snaps to 1.5 dp (the house
misregistration), then the tomato tray-swoosh under it draws left to right
(900 ms total). Tap skips. Then to the Pass, or to First Day on first launch
(`tw_first_day_done` false). Reduce motion: static logo for 700 ms.

### 3.2 The Pass (hub) — a kitchen ticket rail
The whole hub is the kitchen pass wall: steel ticket rails with clipped paper
tickets, lit from above by a warm heat lamp (the only gradient: real light
falloff). Bands, below the safe area: **header 14 %**, **upper rail 38 %**,
**lower rail 40 %**, **footer 8 %**.
- **Header:** the Trayway wordmark printed left; at right a kraft bean pouch
  with the pocket count ("1,240 beans" — bean icon + number).
- **Upper rail — "Terraces":** four tall terrace tickets (each 150 × ~250 dp)
  clipped on a rail; the rail always scrolls sideways (snap per ticket); the
  current terrace's ticket is centred on open. A ticket shows: terrace name
  (heading), a mini drawing of its layout, "Sittings 6/10" and a saucer
  stamp icon with "14/30". Locked: clipped face-down (kraft back) with
  "Opens after Bakery Corner sitting 8". The current ticket sways (±2°,
  2.4 s). Tap → Check Pad.
- **Lower rail — "The day":** five shorter tickets in a 3 + 2 arrangement
  (two rows of clips on one rail bar, no scrolling):
  1. **The Daily Board** (chalk-black ticket with white chalk text: twist
     name, "Regulars 4", a leaf ✓ "Served today" when done),
  2. **Night Service** (navy ticket with string lights; locked = taped
     "After Bakery Corner"),
  3. **Locker** (kraft ticket with a key tag),
  4. **Sachet Tin** (paper ticket with three sachet icons; a tomato dot when a
     new sachet was won),
  5. **Staff Room** (paper ticket with a pin icon).
- **Footer:** a thin printed line "Juno's shift · <weekday>" — no buttons.
- Why: a waiter's day really starts at the ticket rail; every place you can go
  is a ticket you pull. No other sibling game uses a ticket rail.

### 3.3 Check Pad (sitting select, one per terrace)
A guest-check pad page, slightly rotated (−1°), filling the screen below the
top bar ("Back to the Pass" + terrace name stamped). Under the title: the
terrace tip line, and a thin strip of the terrace's floor art. Rows ruled like
a check pad, one per sitting: "No. 7" (global sitting number), little ink
icons of what the sitting has (table count, bus, cat, cup, puddle, VIP,
dessert), the best beans, and three saucer stamps (earned = filled, not yet =
dotted). Locked rows are printed faintly with a padlock icon and
"Win No. 6 first". The next unwon open sitting has a butter marker swipe.
The pad auto-scrolls to it. Tap an open row → Sitting.

### 3.4 Sitting (gameplay)
- **HUD strip (top, 60 dp + safe area):** a torn kraft ticket: left the clock
  (time left "1:08", tomato in the last 10 s with a soft tick each second),
  centre the beans (bean icon + count, hops on change), right 3 huff rings
  (empty rings; a huff stamps a cross-hatched plum ring) and the pause button
  (48 dp).
- **Streak bar (24 dp, under the HUD):** a chip "Hot Streak ×1.5" whose
  underline drains over the 4 s window; hidden when streak ≤ 1.
- **Terrace (middle):** the board is scaled to fit **both** width and height
  of the space left: tile width = min((W − 16)/7, H_avail/(10 × 0.86 + 0.6)),
  capped at 64 dp. Guests sit at tables with an order bubble above: dish
  icon, table number and a **patience ring** that empties; < 50 % the ring
  gets a dashed outline, < 25 % the bubble wobbles and shows "!" (never colour
  alone). VIPs wear a butter bow-tie and a gold-edged bubble. Plates on the
  hatch/bar counters show their table tags. The drawn path is a dotted teal
  line with an arrow head at its end. Reserved tables show a folded card.
- **Tray strip (bottom, 56 dp + safe area):** Juno's tray from above with one
  slot per capacity (2–4): carried plates show dish + table number; empty
  slots are dotted circles.
- **Banners** slide in under the streak bar for 1.2 s: "TOUR BUS!" (tomato),
  "Quick Cup!" (butter), "Hot Streak ×2!" (teal), "mrrp!" (small, near Juno),
  "hmph…" (small, plum, near the table).

### 3.5 Break Room (pause overlay)
A cream napkin folded over the terrace (terrace dimmed 55 %). On the napkin:
"Break Room" title, the sitting name ("Bakery Corner · No. 3", "The Daily
Board", "Night Service"), three printed lines: **Back to the floor**,
**Start over**, **Clock out** (campaign → Check Pad; Daily Board and Night
Service → the Pass), and two paper toggles **Sound effects** / **Music**.

### 3.6 Receipt (result)
A till receipt prints up from the bottom (600 ms). Lines (label left, value
right, label style): "Plates served 18", "Best Hot Streak 6", "Tour Bus beans
96", "Huffs 1", a dashed rule, then "BEANS 412" (display style), then the
saucers stamped one by one (250 ms apart). Headers:
- Campaign win "Sitting served — thank you!"; lose "Closed early" (3 huffs) or
  "Short of the pot" (under the 1-saucer target), plus one kind tip line
  (rotating: "Sweep two tables per trip." / "Grab plates as they come up." /
  "Tap a table when you're in a hurry.").
- Daily Board: header "Daily Board served" or "Closed early"; extra lines
  "Daily bonus +100" (first finish today) and "Regulars 5 days". No saucers.
- Night Service: header "Night Service — 3:24 on the floor"; line "Best
  1,020"; no saucers.
- New best → butter "Best!" sticker. New sachets → a sachet card slides in
  ("New sugar sachet: Bus Wrangler").
- Buttons: campaign win: **Next sitting** (if any) · **Again** · **To the
  Pass**; campaign lose: **Again** · **To the Pass**; Daily Board: **To the
  Pass** only (it is played once for the bonus, replays allowed from the
  ticket); Night Service: **Again** · **To the Pass**.

### 3.7 First Day (how to play, interactive)
A guided mini sitting on `bakery_a` with 2 tables (tables 1 and 2), no
timer, no huffs (patience display-only: the ring can drain but nobody huffs).
Each step shows a printed step card at the top and a ghost finger:
1. "Draw a line from Juno to the hatch." A plate for table 1 is ready on the
   hatch. Next when the tray holds a plate.
2. "Now draw to table 1." Next on delivery.
3. "Tap a table to walk there too." Guest + ready plate at table 2; the card
   says to pick it up then tap table 2. Next on delivery.
4. "Fast deliveries make a Hot Streak." Two ready plates (tables 1 and 2).
   Next when both are delivered; if the second came > 4 s after the first the
   card says "Close! Try again quicker." and repeats the step once, then moves
   on anyway.
5. "Watch the patience ring. Three huffs close the sitting." A guest sits at
   table 1 and its ring drains to 30 % over 3 s (display only). Next on tap
   of "Got it".
6. "Ready for your first sitting?" → **Serve sitting 1** / **Back to the
   Pass**.
Both final buttons, and the skip link "Skip First Day" (top-right, any
step), set `tw_first_day_done`. Opens on first launch; again from the Staff
Room ("First Day again").

### 3.8 Locker (spend beans)
An open staff locker: top half **Kit** (upgrades on hooks), bottom half
**Aprons** (on hangers, 3 × 2 grid of swatches). Each kit row: name, line,
level pips (filled/empty with "Lv 1/2" text), price (bean icon + number) and
a stamp button **Buy** — or "Need 120 more" (night text on a paper chip) when
short, or "Max" when full. Aprons: swatch, name, price or **Wear** / "Worn ✓".
Fixed prices, nothing random, nothing for real money.

| Item | Levels | Effect | Prices (beans) |
|---|---|---|---|
| Sneakers | 2 | +10 % walking speed per level | 300, 700 |
| Wide Tray | 2 | tray capacity 3, then 4 | 500, 1200 |
| Bell Charm | 2 | +10 % guest patience per level | 400, 900 |
| Aprons | 6 | cosmetic apron on Juno | Teal (owned, worn), Tomato 150, Butter 250, Gingham 400, Night Stripe 500, Sachet Print 600 |

### 3.9 Sachet Tin (stats and sachets)
A round tin seen from above with its lid off. Two tabs: **Sachets** — 18
sugar sachets in a 3-column grid; won ones printed in colour with the date,
unwon ones a dotted outline with their condition. **Tally** — the stat rows:
Sittings played, Sittings won, Plates served, Beans earned, Best Hot Streak,
Huffs, Biscuit meetings, Quick Cups, VIPs served, Regulars best, and Night
Service best for each terrace. Opening the tin clears the new-sachet dot.

### 3.10 The Daily Board
A chalkboard page: today's date, "Today: Rain Garden No. 22", the twist name
and its line, today's best beans, "Regulars 4 (best 9)". Stamp button
**Serve the board**; "Daily bonus +100 beans the first time today" (or "Bonus
collected ✓"). Back → Pass.

### 3.11 Night Service (endless)
Picker page: one ticket per terrace (opened terraces only; locked show
"Opens with <terrace>"), each with its best ("Best 1,020"). Tap → run.
Dials for terrace *t*: that terrace's **layout B** with the dials of the
first sitting of its B half (tables, patience, vip, cat, cup), `arrive`
starting at that value and shrinking 3 % every 15 s (floor 2.6 s); a Tour Bus
every 45 s (12 s each); no timer (clock counts up); ends at 3 huffs. Opens
once `tw_unlocked ≥ 9` (Bakery Corner's last sitting won). `tw_late_runs`
goes up by 1 when a run starts; seed = `tw_late_runs + 77` (before the
increment). Beans go to the pocket; best per terrace saved.

### 3.12 Staff Room (settings)
A cork board with pinned paper switches: **Sound effects**, **Music**,
**Vibration**, **Reduce motion**. Below, printed lines: **First Day again**,
**Privacy note**, **Hand in apron**, and small **Font licence** (Flutter
licence page; the OFL is registered with `LicenseRegistry`).

### 3.13 Privacy Policy
Short, plain, standard text (about 120 words, five headings) from
`templates/IN_APP_PRIVACY.template.md`, with no theme words: We don't collect
your data · What stays on your phone · Deleting your data (Settings → Reset
Progress, clear storage, or uninstall) · Children · Support (through the
developer details on the Google Play page). No developer name, email,
website, ads or purchases mentioned.

### 3.14 Hand in apron (reset confirm)
A staff notice sheet with a pin: "Hand in your apron?" / "All saucers, beans,
Locker items, sachets and streaks will be wiped. Your Staff Room choices stay." Buttons
**Keep my apron** (secondary, focused) and **Hand it in** (stamp). After
reset → the Pass; First Day shows next launch.

## 4. Screen flow

```mermaid
flowchart TD
  Splash -->|first launch| FirstDay
  Splash --> Pass
  FirstDay -->|Serve sitting 1| Sitting
  FirstDay -->|Back / Skip| Pass
  Pass --> CheckPad
  Pass --> Daily[The Daily Board]
  Pass --> NightPick[Night Service picker]
  Pass --> Locker
  Pass --> Tin[Sachet Tin]
  Pass --> StaffRoom
  CheckPad --> Sitting
  Daily --> Sitting
  NightPick --> Sitting
  Sitting --> BreakRoom
  BreakRoom -->|Back to the floor / Start over| Sitting
  BreakRoom -->|Clock out| CheckPad
  BreakRoom -->|Clock out, daily/night| Pass
  Sitting --> Receipt
  Receipt -->|Next sitting / Again| Sitting
  Receipt -->|To the Pass| Pass
  StaffRoom --> FirstDay
  StaffRoom --> Privacy
  StaffRoom --> Reset[Hand in apron]
  Reset --> Pass
  CheckPad -->|back| Pass
  Locker -->|back| Pass
  Tin -->|back| Pass
  StaffRoom -->|back| Pass
  Privacy -->|back| StaffRoom
  Daily -->|back| Pass
  NightPick -->|back| Pass
```
System back on every screen goes to where it came from; on the Pass it leaves
the app. In a sitting, back opens the Break Room.

## 5. Content shape

**43 sittings in 4 terraces (8 / 10 / 12 / 13), plus The Daily Board and
Night Service.** Why: sittings are short (60–90 s), so 43 is about an hour of
campaign with steady pressure; four terraces each add one clear twist and the
terraces grow. Siblings use 40, 42, 44, 46, 48, 50, 52, 54, 56, 64, 70 and 75
levels; 43 is new, and so is this 8/10/12/13 split.

| # | Terrace | Sittings | New this terrace | Finale |
|---|---|---|---|---|
| 1 | Bakery Corner | 1–8 | drawing, tray, Hot Streak; Tour Bus from sitting 3 | No. 8: 6 tables, fastest arrivals of the terrace |
| 2 | Fountain Court | 9–18 | Biscuit the cat; Quick Cup from No. 14 (second layout) | No. 18: 8 tables round the fountain |
| 3 | Rain Garden | 19–30 | puddles (half speed when leaving one) | No. 30: 10 tables, puddle maze |
| 4 | Harbor Deck | 31–43 | VIP guests; the dessert bar (second pickup) | No. 43: 12 tables, two pickup points |

## 6. Difficulty

### 6.1 Dials
`tables`, `arrive` (mean seconds between guests), `patience` (s), `length`
(s), `rushAt` (Tour Bus start times), `cat`, `cup`, `vip` (chance). Cook
3.0 s, eat 5.0 s everywhere.

### 6.2 Ramp
Each terrace has two halves (layout A, then layout B). Inside a half every
dial is a straight line from its first to its last sitting (f = i/(n−1)),
round-half-up: tables to integer, length to integer s, arrive to 0.01 s,
patience to 0.1 s, vip to 0.01. Tour Bus at roundHalfUp(length × 0.55).

| Half | Layout | Sittings | tables | arrive | patience | length | Flags |
|---|---|---|---|---|---|---|---|
| Bakery A | bakery_a | 1–4 | 4 | 6.0 → 5.0 | 26 → 24 | 60 → 70 | bus from No. 3 |
| Bakery B | bakery_b | 5–8 | 6 | 5.0 → 4.2 | 25 → 23 | 75 | bus |
| Fountain A | fountain_a | 9–13 | 6 | 5.0 → 4.2 | 25 → 24 | 75 | bus, cat |
| Fountain B | fountain_b | 14–18 | 8 | 5.6 → 4.8 | 31 → 30 | 75 → 80 | bus, cat, cup |
| Garden A | garden_a | 19–24 | 8 | 5.4 → 4.5 | 31 → 30 | 80 | bus, cat, cup |
| Garden B | garden_b | 25–30 | 10 | 5.2 → 4.4 | 30 → 29 | 80 → 85 | bus, cat, cup |
| Harbor A | harbor_a | 31–36 | 10 | 5.6 → 4.8 | 33 → 32 | 85 | bus, cat, cup, VIP 0.15 → 0.25 |
| Harbor B | harbor_b | 37–43 | 12 | 6.2 → 5.4 | 38 → 37 | 85 → 90 | bus, cat, cup, VIP 0.20 → 0.30 |

Measured with the prototype (40 seeds per sitting; human-limited bots:
casual re-plans every ~1.1 s and dithers 12 % of the time, skilled every
~0.4 s and serves lowest patience first). Share of runs closed early:
Bakery and Fountain A 0 % for both; Fountain B casual 8–20 %, skilled 0–8 %;
Garden A 0 %; Garden B casual 0–8 %; Harbor A casual 5–20 %, skilled 0–2 %;
Harbor B casual 10–33 %, skilled 8–20 % (the finale). Garden A is a breather
after the Fountain finale (roomier layout) — the only place pressure drops,
by design. Skilled best Hot Streaks reach 8–11 on later terraces.

### 6.3 Layouts (7 × 10, row 0 at the top)
```
bakery_a   bakery_b   fountain_a fountain_b garden_a   garden_b   harbor_a   harbor_b
###H###    ##H####    ###H###    H######    ###H###    ##H##.#    #H###D#    H#####D
...S...    ..S....    ...S...    S......    ...S...    ..S..~.    .S.....    S......
.......    .T.#.T.    .T...T.    ..T.T..    .T.~.T.    T..#..T    .T...T.    ..T.T..
.T...T.    .......    ...#...    .#...#.    ..~.~..    .~...~.    .......    T.....T
.......    T.....T    .T.#.T.    T.....T    T.....T    .T.#.T.    T.#.#.T    ..#~#..
..#.#..    ...#...    ...#...    ..###..    .#.~.#.    ..~.~..    .......    T.....T
.......    .T...T.    .T...T.    T.....T    T..~..T    T..#..T    .T.~.T.    ..T.T..
.T...T.    .......    .......    .#...#.    ..~.~..    .~...~.    ...#...    .#...#.
.......    #.....#    T.....T    ..T.T..    .T...T.    .T...T.    T.....T    T.....T
..T#T..    ..T.T..    ...T...    .......    ...T...    ..T.T..    ..T.T..    .T...T.
```
Table counts: 6, 8, 8, 8, 10, 10, 10, 12. These strings are the source of
truth (`lib/data/layouts.dart`). garden_a's (0,5) and (6,5) are walled off
by planters; spawns (cat, cup) only use cells reachable from S.

### 6.4 Saucer targets
Computed once by `tool/tune_shifts.dart` with the Dart bots (60 seeds per
sitting, base stats, no upgrades) and written to
`lib/data/shift_targets.dart`:
- 1 saucer = roundHalfUp(casual median × 0.85 / 5) × 5
- 3 saucers = roundHalfUp(skilled median × 0.95 / 5) × 5
- 2 saucers = roundHalfUp((one + three) / 2 / 5) × 5; if three < one + 20,
  set two = one + 10 and three = one + 20.
Each sitting's seed is fixed at `7300 + 13 × number`, so the same sitting
plays the same guests every time and players can learn it.

## 7. Retention

### 7.1 The Daily Board
- `dayKey` = local date `yyyymmdd`. Pick RNG = mulberry32(`dayKey × 31 + 7`):
  first draw picks the sitting uniformly among 1..`tw_unlocked`, second draw
  picks the twist (3 equally likely). The run uses its own seed
  `dayKey × 31 + 11`.
- Twists: **Busy Day** — the bus comes twice, at 30 % and 70 % of the length;
  **VIP Day** — VIP chance 0.4 on any terrace; **Cup Day** — a Quick Cup from
  8 s, the next 10 s after one is taken.
- The day is fixed when the run **starts** (a run crossing midnight counts for
  the day it started). No saucers. First finish (not closed early) of the day:
  +100 beans and Regulars update.
- **Regulars:** finishing on the day right after the last finished day adds
  1; otherwise it becomes 1. Shown value: if the last finished day is before
  yesterday, show 0. `tw_regulars_best` keeps the best.

### 7.2 Night Service — see §3.11.

### 7.3 Sugar Sachets (18)
| id | Sachet | Condition |
|---|---|---|
| first_plate | First Plate | Serve 1 plate. |
| full_tray | Full Hands | Carry a full tray. |
| streak5 | Warm Streak | Reach a Hot Streak of 5. |
| streak8 | Blazing Feet | Reach a Hot Streak of 8. |
| bus6 | Bus Wrangler | Serve 6 plates during one Tour Bus. |
| no_huffs | Not a Hmph | Win a sitting with no huffs. |
| cat_friend | Cat Friend | Meet Biscuit 10 times. |
| cups10 | Quick Feet | Grab 10 Quick Cups. |
| vip10 | Gold Service | Serve 10 VIPs. |
| bakery | Bakery Regular | Win Bakery Corner No. 8. |
| fountain | Fountain Regular | Win Fountain Court No. 18. |
| garden | Garden Regular | Win Rain Garden No. 30. |
| harbor | Harbor Regular | Win Harbor Deck No. 43. |
| saucers30 | Saucer Stack | Earn 30 saucers. |
| saucers129 | Full Cupboard | Earn all 129 saucers. |
| night1000 | Night Owl | Earn 1,000 beans in one Night Service. |
| regular7 | A True Regular | Keep Regulars for 7 days. |
| kitted | Fully Kitted | Own every Kit level. |

Counted per run from `ShiftResult`: trayFilled, bestStreak, maxRushServed,
huffs, catBumps, cupsTaken, vipServed. Totals live in the tally.

### 7.4 Locker and pocket
Beans come only from play. The pouch on the Pass shows the pocket (spendable);
the tally keeps lifetime beans.

## 8. Saved data (shared_preferences, prefix `tw_`)
| Key | Type | Content | Reset by Hand in apron |
|---|---|---|---|
| tw_best | String (JSON map sitting→int) | best beans per sitting | yes |
| tw_saucers | String (JSON map sitting→0..3) | best saucers per sitting | yes |
| tw_unlocked | int | highest opened sitting (1..43) | yes |
| tw_pocket | int | beans to spend | yes |
| tw_kit | String (JSON map id→level) | sneakers, tray, charm | yes |
| tw_aprons | String (JSON list) | owned aprons | yes |
| tw_apron | String | worn apron | yes |
| tw_sachets | String (JSON map id→ISO date) | won sachets | yes |
| tw_new_sachet | bool | dot on the Sachet Tin ticket | yes |
| tw_tally | String (JSON map) | counters of §3.9 incl. lifetime beans | yes |
| tw_night_best | String (JSON map terrace index 0..3→int) | Night Service bests | yes |
| tw_late_runs | int | Night Service runs started (seed) | yes |
| tw_daily_day | int | last dayKey finished | yes |
| tw_daily_best | String (JSON {day, beans}) | best Daily Board beans of the day | yes |
| tw_regulars, tw_regulars_best | int | streaks | yes |
| tw_first_day_done | bool | tutorial finished or skipped | yes |
| tw_sfx, tw_music, tw_vibe, tw_reduce_motion | bool | settings | no (kept) |

In memory only (per visit): the running sitting, path, tray, banners, the
receipt's new-sachet queue.

## 9. Copy sheet

Theme words are in *italics*; everything else is plain.

| Where | String | Job |
|---|---|---|
| Splash | Trayway · *Opening the shutters* | wordmark |
| Home | 1,240 *beans* | pocket |
| Home | Chapters / Daily | rail labels (printed small) |
| Home | Levels 6/10 · 14/30 | chapter ticket progress (star icon before 14/30) |
| Home | Opens after Bakery Corner level 8 | locked chapter |
| Home | Daily Challenge · *Busy Day* · Streak 4 · Served today ✓ | daily ticket |
| Home | *Night Service* · After Bakery Corner | endless ticket / locked |
| Home | Shop · Achievements · Settings | tickets |
| Home | *Juno's shift* · Thursday | footer |
| Level list | Level 7 · Best 412 · Win Level 6 first | rows |
| Level list | Back to Home | back (semantics) |
| HUD | 1:08 · beans · Pause · Upset guests 1 of 3 | clock, count, semantics |
| HUD | *Hot Streak* ×1.5 | streak chip |
| Banner | *TOUR BUS!* · *Quick Cup!* · *Hot Streak ×2!* · mrrp! · hmph… | events |
| Board | Reserved | unused table |
| Pause | Paused · Resume · Restart · Quit Level · Sound effects · Music | pause |
| Results | Level complete! · Level failed · Time's up | headers |
| Results | Daily Challenge complete! · *Night Service* — 3:24 on the floor | mode headers |
| Results | Plates served · Best Hot Streak · Tour Bus beans · Upset guests · BEANS · Daily bonus +100 · Streak 5 days · Best 1,020 | lines |
| Results | Best! · Achievement unlocked: <name> | stickers |
| Results | Next Level · Again · Home | buttons |
| Results | Sweep two tables per trip. · Grab plates as they come up. · Tap a table when you're in a hurry. | lose tips |
| Tutorial | Tutorial · Skip Tutorial · the 6 step lines of §3.7 (… Three upset guests end the level.) · Close! Try again quicker. · Got it · Play Level 1 · Back to Home | tutorial |
| Shop | Shop · Upgrades · Aprons · Buy · Wear · Worn ✓ · Max · Need 120 more · Lv 1/2 | shop |
| Shop | Sneakers — Walk 10% faster. · Wide Tray — Carry one more plate. · Bell Charm — Guests wait 10% longer. | upgrade lines |
| Shop | Teal · Tomato · Butter · Gingham · *Night Stripe* · *Sugar Print* | aprons |
| Achievements | Achievements · Awards · Stats · 9/18 unlocked · Levels played · Levels won · Upset guests · Best daily streak · the other stat labels of §3.9 · the achievement names/conditions of §7.3 | achievements |
| Daily Challenge | Daily Challenge · Today: <chapter> Level <n> · *Busy Day* — The tour bus comes twice. · *VIP Day* — More VIPs in every level. · *Cup Day* — Quick Cups keep coming. · Streak 4 (best 9) · Play · Daily bonus +100 beans the first time today · Bonus collected ✓ | daily |
| Night Service | *Night Service* · Pick a chapter · Best 1,020 · Opens with <chapter> | picker |
| Settings | Settings · Sound effects · Music · Vibration · Reduce motion · Replay Tutorial · Privacy Policy · Reset Progress · Font licence | settings |
| Privacy | Privacy Policy · We don't collect your data · What stays on your phone · Deleting your data · Children · Support | short standard text |
| Reset | Reset all progress? · All levels, stars, beans, shop items, achievements and streaks will be deleted. Your settings stay. · Cancel · Reset | confirm |
| Chapters | *Bakery Corner · Fountain Court · Rain Garden · Harbor Deck* | names |
| Chapter tips | Sweep two tables per trip. · Biscuit naps where she likes. Walk around. · Puddles slow you down. Go round. · VIPs tip double but wait less. Desserts come from the bar. | level list line |

Standard screens and controls always use their plain names.

## 10. Notes for the engine
- `docs/prototype/shift_sim.py` is the reference (it still calls sittings
  "shifts" and the bus "rush"). The Dart engine adds the dish roll, Biscuit's
  reachable start rule, the reachable-cup rule and the upgrade multipliers.
  With base stats a Dart bot run of bakery_a sitting 1 must serve within
  ±10 % of the prototype's mean served count (the engine phase checks this).
- Class names in code keep "Shift" (`ShiftEngine`, `ShiftConfig`) — players
  never see them.
