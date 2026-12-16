# Trayway — Design Language

## World: café paper goods, printed in two inks

Everything in Trayway looks like the printed paper a busy café runs on:
order tickets, the guest-check pad, the till receipt, sugar sachets, paper
bags, napkins and coasters. They are printed **flexo/riso-style in two spot
inks** — deep **café teal** and **tomato** — on **cream** and **kraft**
paper, with **butter yellow** as the one reward colour (beans, saucers).

Signature detail (the one discipline borrowed from riso print): **the two
inks sit 1–2 dp off-register.** Any printed shape drawn in tomato has a teal
key line offset by (1.5, 1) dp, and logo/title lettering has a tomato shadow
pass offset (2, 2) dp at 100 % opacity, no blur. This is ink, not a shadow:
it is applied only to printed marks (logo, titles, stamps, icons), never to
buttons-as-boxes or panels. Reduce motion has no effect on it (it's static).

Paper has **grain**: a single tiling 512×512 grain texture (generated) at
6–8 % multiply over every paper surface. No other textures.

## Palette (every colour has one job)

| Token | Hex | Job |
|---|---|---|
| `paper` | `#F6EEDC` | page background (cream paper) |
| `kraft` | `#D9B98C` | secondary paper: bags, ticket backs, tray strip, Locker door |
| `kraftDeep` | `#B8925F` | kraft fold lines, ticket rail clips, disabled ink on kraft |
| `ink` | `#1F4E4D` | café teal: all body text, line art, icons, the drawn path |
| `inkSoft` | `#44686A` | secondary text on paper (5.3:1 on paper); never on kraft |
| `tomato` | `#D9483A` | the "act now" ink: the one primary action per screen, the Tour Bus, the clock's last 10 s. It is also the house second ink, so printed marks (titles, stamps, icons' fill pass) use it as print, never as decoration |
| `butter` | `#F2C14E` | beans, saucer highlight, VIP, new-best sticker; never text on paper |
| `night` | `#25211D` | text on butter and on tomato-light surfaces; HUD numerals |
| `plum` | `#7E4B73` | huffs and lose states (soft, not alarming; red is taken by action) |
| `leaf` | `#4C8A4A` | success ticks (daily served, sachet won) — always with a ✓ shape |

Contrast checks (measured): `ink` on `paper` 8.1:1, `inkSoft` on `paper`
5.3:1, `ink` on `kraft` 5.0:1, `night` on `kraft` 8.6:1, `night` on `butter`
9.5:1, `paper` on `ink` 8.1:1, `paper` on `tomato` 3.7:1 — so text on tomato
is only ever ≥ 18 sp ExtraBold (large text). Disabled text on kraft is never
used: disabled states put `night` text on a `paper` chip.

Terrace floors (art only, not UI): Bakery terracotta tiles `#C98B5E`/`#B8774D`,
Fountain pale stone `#D8D2C4`/`#C6BEAD`, Garden green decking
`#7FA36B`/`#6C8F59`, Harbor blue-grey boards `#8FA3AE`/`#7C909B`.
All floor art is printed in the same two-ink manner (teal key lines).

Guest dishes, VIPs, hatch/bar plates are never told apart by colour alone:
each dish has its own icon shape, plates carry the table number, VIPs have a
bow-tie shape, the dessert bar has an awning shape.

## Typography

One family: **Bricolage Grotesque** (Google Fonts, SIL OFL 1.1) — a
characterful grotesque with ink traps that looks like packaging print.
Bundled as static instances made with fontTools from the variable font
(no runtime fetching): `assets/fonts/BricolageGrotesque-Regular.ttf` (400),
`-SemiBold.ttf` (600), `-ExtraBold.ttf` (800), and
`BricolageGrotesqueCondensed-ExtraBold.ttf` (800, width 75, display
optical size) as family `BricolageCondensed` for titles and the HUD clock.
OFL text in `assets/fonts/OFL.txt`, registered with `LicenseRegistry`.

| Style | Family / weight | Size / line | Use |
|---|---|---|---|
| display | Condensed 800 | 48 / 1.0, tracking −0.5 | splash wordmark, Receipt BEANS total |
| title | Condensed 800 | 30 / 1.05 | screen titles (stamps), banners |
| heading | 800 | 20 / 1.2 | ticket names, section heads |
| body | 400 | 16 / 1.4 | hints, descriptions (measure ≤ 60 ch) |
| label | 600 | 14 / 1.2, tracking +0.4, CAPS allowed | receipt lines, small links |
| button | 800 | 18 / 1.15 | stamp button labels (large text on tomato) |
| hud | Condensed 800, tabular figures | 26 / 1.0 | clock, beans |
| small | 600 | 12 / 1.2 | table numbers on plates, sachet dates |

Numbers that change (clock, beans, prices) use
`FontFeature.tabularFigures()`. Layouts wrap at large text scales (tested
at 1.3×).

## Spacing and layout

- Base unit 4 dp. Scale: 4, 8, 12, 16, 24, 32, 48.
- Screen side margin 20 dp; between groups 24–32 dp; inside a group 8–12 dp.
- Everything inside `SafeArea`; the HUD strip sits below the status bar
  inset; the tray strip sits above the gesture inset.
- Phone range 360×640 → 430×930: the terrace board fits both ways: tile
  width = min(64, (W − 16)/7, H_avail/(10 × 0.86 + 0.6)) dp, tile height =
  width × 0.86 (GDD §3.4). The Pass's bands are 14/38/40/8 % of the height
  below the safe area; the upper ticket rail always scrolls sideways (snap per
  ticket).
- Tap targets ≥ 48×48 dp everywhere. On the board, taps within 0.75 tile of a
  table/hatch/bar centre count as that object, so object targets stay ≥ 48 dp
  even when tiles are 40 dp; floor taps snap to the nearest tile centre.
- Hierarchy through size, weight and space first; separators are printed
  dashed rules (receipt) or ruled lines (check pad) — no boxed cards, no cards
  inside cards, no borders on everything.

## Screen ideas chosen, and why

| Screen | Idea | Why |
|---|---|---|
| Hub (The Pass) | a kitchen ticket wall: an upper rail of terrace tickets (sideways scroll) and a lower rail of five day tickets, lit by a heat lamp | a waiter's day starts at the ticket rail; every destination is a ticket you pull |
| Sitting select | one guest-check pad page per terrace (the Check Pad), ruled rows | the check pad is what a waiter holds; rows suit 8–13 sittings |
| Gameplay | full-bleed board between a torn ticket strip (HUD) and the tray strip | the eye stays on the terrace; HUD and tray are paper at the edges |
| Result | a till receipt that prints up | the bean count reads like a receipt; lines make the bonus maths readable |
| Pause | a napkin folded over the board | a quick break, not a new place |
| Shop | an open staff locker: hooks left, hangers right | upgrades are kit, aprons are clothes |
| Stats/collectibles | the Sachet Tin: a round tin of sugar sachets + a tally tab | sugar sachets are the café's own little printed collectibles |
| Settings | cork board with pinned paper switches | the staff-room notice board |

No sibling game uses a ticket rail, a guest-check pad, a till receipt, a
locker or a sachet tin (a sibling uses order books/cards and a shop counter,
so Trayway avoids both).

## UI elements

- **Primary button ("stamp"):** tomato ink rectangle, 2 dp corner radius,
  label in `button` style (18 sp ExtraBold) in `paper`, a teal key line offset (1.5, 1) dp
  (misregistration). Pressed: the tomato pass shifts into register (offset
  0) and scales 0.97 — the "stamp" lands. One primary per screen.
- **Secondary button:** text in `ink` with a printed underline (2 dp, offset
  4 dp) — like a printed menu line. Height still ≥ 48 dp.
- **Disabled:** `night` text on a `paper` chip (2 dp radius), no underline,
  with a written reason ("Need 120 more").
- **Toggle (Staff Room):** a paper tab with a hole punch; ON = tomato tab
  pinned to the right with "ON", OFF = kraft tab to the left with "OFF"
  (text + position, never colour alone).
- **Dialog (Hand in apron):** a staff notice sheet with a pin at the top,
  centred, paper colour, 24 dp padding, buttons stacked: secondary then
  primary.
- **HUD strip:** kraft ticket with a torn bottom edge (zig-zag path, 6 dp
  teeth); numerals in `night`.
- **Saucer stamp:** filled tomato circle with a paper inner ring and a teal
  key-line offset = earned; dotted `inkSoft` circle = not earned.
- **Icons:** drawn by `tool/make_art.py` as one consistent 2.5 dp teal
  stroke set on transparent PNG (bus, cat, cup, puddle, VIP bow-tie, dessert
  awning, table, padlock, pause, back, sound, music, vibration, motion, bean,
  saucer, key, sachet, pin, lights, chalk, 6 dish icons). No emoji, no stock icon font for game UI.

## Motion

Personality: **brisk and bouncy, like a waiter weaving** — quick out,
springy settle.
- Standard: 180 ms `Curves.easeOutCubic` for UI changes; 260 ms
  `Curves.easeOutBack` (overshoot 1.2) for things landing (stamps, plates on
  the tray, tickets).
- Juno: walks with a 2-frame bob (±2 dp vertical) per cell; the tray tilts
  ±4° on turns; when stalled by Biscuit, a small "mrrp!" pop.
- Guests: sit-down pop (scale 0.6 → 1, 260 ms back); huff: puff cloud
  expands and fades (500 ms), guest slides off.
- Delivery: plate arcs from tray to table (220 ms), "+18" bean number floats
  up 24 dp and fades (700 ms), the bean counter hops.
- Tour Bus: banner slides in (180 ms) with the little bus rolling in from the
  left; board edges get a 6 % tomato vignette for the 12 s.
- Pass: the current terrace ticket sways ±2° (2.4 s loop); tickets lift 4 dp
  on press.
- Receipt: paper feeds up 600 ms linear (printer), saucers stamp 250 ms apart.
- Screen transitions: shared-axis horizontal slide 220 ms (paper sliding
  across the counter).
- **Reduce motion** (setting OR `MediaQuery.disableAnimations`): no bob, no
  swings, no sway, no floating numbers (the bean number still appears, static,
  600 ms), banners appear without sliding, receipt shows at once, transitions are
  120 ms fades. Juno still moves cell to cell (that's gameplay), with no
  bob.

## Art style

Flat printed shapes, two inks (teal key line + tomato or butter fill) on
paper/kraft/floor colours, with 1.5 dp misregistration between fill and key
line, and paper grain. Characters are simple and round-shouldered, faces are
two dots and a short line — friendly, never detailed. Everyone is fully
dressed in café-ordinary clothes. Soft ink shadows (ellipse, `ink` at 18 %)
under standing objects.

`tool/make_art.py` produces (PNG, transparent unless noted):
- `assets/art/grain.png` 512×512 tiling grain
- `assets/art/floor_<terrace>.png` ×4 — one floor tile 192×158 (2 variants
  stacked as 192×316 sheet: plain, alternate)
- `assets/art/planter.png`, `puddle.png`, `table.png`, `table_reserved.png`,
  `hatch.png`, `dessert_bar.png` (each 192 wide, standing objects up to 240
  high)
- `assets/art/juno_<apron>.png` ×6 (aprons) — 2 frames each in a 2×1 sheet,
  facing right (flip for left), 144×192 per frame
- `assets/art/guest_<n>.png` ×6 guests seated (144×168), `vip_bowtie.png`
- `assets/art/cat.png` (2 frames: sitting, hop) 144×120
- `assets/art/quick_cup.png` 96×96
- `assets/art/dish_<id>.png` ×6: noodles, croissant, fruit cup, toast, soup,
  cake (96×96)
- `assets/art/icons/<name>.png` icon set listed above (96×96, teal stroke)
- `assets/art/pass_bg.png` 1080×1920 (opaque): the kitchen pass wall (white
  subway tiles printed in teal line, two steel rails at 26 % and 62 % height,
  heat-lamp glow as a real warm light falloff at the top)
- `assets/art/ticket_back.png` kraft ticket back 300×500, `clip.png` rail
  clip 90×60, `bus.png` tour bus 240×150, `string_lights.png` 600×80,
  `tin.png` sachet tin lid-off 900×900, `sachet_<id>.png` ×18 sachets
  180×240 (each printed with its own little motif)
- `assets/art/ticket_<terrace>.png` ×4 mini layout drawings 240×180
- `assets/art/logo.png` wordmark 1200×400 with a tray swoosh
- `assets/art/receipt_edge.png` zig-zag edge strip
- `docs/art_contact_sheet.png` contact sheet of everything (for review)

## Sound style

All synthesised by `tool/make_sfx.py` (WAV, 44.1 kHz mono, short, soft
attack). Bright café sounds, nothing harsh:
`tap` (paper tick), `draw` (soft pencil scratch, played at most every 120 ms
while drawing), `pickup` (two-note plate clink), `deliver` (warm counter
"ding"), `streak` (rising chime, pitch steps up with the streak), `huff`
(low soft "hmph" downward blip), `bus` (friendly two-tone bus horn "beep
beep" + air-brake hiss, 1.2 s), `cup`
(quick whoosh), `cat` (short "mrrp" chirp), `stamp` (rubber stamp thunk),
`win` (bright 4-note jingle), `lose` (gentle 3-note fall), `unlock` (paper
flip + chime), `buy` (till drawer), plus `music_loop` (24 s seamless loop:
brushed shuffle beat + plucked bass + light marimba melody, 104 bpm) and
`music_rush` (same loop at a brighter layer, crossfaded during the Tour
Bus). Music volume 0.45, sfx 0.8.

## Launcher icon and store art

Made by `tool/make_store_art.py` (icon, adaptive foreground, `store/icon-512.png`,
`store/feature-graphic.png`, web icons).

- Background: `tomato` `#D9483A` with a soft light falloff.
- Foreground: Juno's rectangular kraft serving tray in 3/4 view, tipped about
  5° as if carried, with handle slots and an ink-edged side; a teal cup on a
  butter saucer on the back rim; the cream dotted route line sweeping under
  it to an arrowhead. **"Trayway"** is printed across the tray's cream centre
  in Bricolage Grotesque Condensed ExtraBold, teal with the tomato second
  print, warped with the tray's perspective. Rim light from the top left,
  soft shadow under the tray.
- Name and emblem sit inside the centre 66 % so the round adaptive mask never
  cuts them; reads at 96 px, recognisable at 48 px.
- Feature graphic (1024×500): a diagonal split. A torn cream guest-check
  ticket (top left) carries the title and the tagline "Draw the route. Serve
  the rooftop."; across the tear, Juno in the tomato apron steps onto the
  sunlit terracotta terrace with a cake, the dotted route running past
  Biscuit to a waiting table.

## Banned (from the skill and impeccable's craft floor)

No gradients except real light (the heat-lamp falloff on the Pass); no
glassmorphism; no drop-shadow soup (only the ink ellipse under objects and a
single soft 8 dp blur under lifted paper); no cards in cards; no borders on
everything; no emoji or unicode as icons; no kicker/eyebrow labels above
headings; no hard offset block shadows (the misregistration is ink, applied
only to printed marks); no centred stacks of identical pill buttons; no
colour without a job; no grey secondary text (use `inkSoft`).
