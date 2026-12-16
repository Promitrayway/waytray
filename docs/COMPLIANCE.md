# Trayway — Play compliance

Audited 16 December 2026 (game-launch Stage 2): all code in `lib/`, every
image in `assets/art/` (via `docs/art_contact_sheet.png`) and `assets/icon/`,
the sound recipes in `tool/make_sfx.py`, the art and store-art scripts in
`tool/`, every UI string (GDD §9 copy sheet and a word scan of `lib/`),
`pubspec.yaml`, the Android manifests, and the store listing text in
`store/STORE_LISTING.md`. **All 14 answers are NO.**

| # | Question | Answer | Design reason | Audit evidence |
|---|---|---|---|---|
| 1 | Violence, blood or gore? | **NO** | No combat or harm. Bumping the cat just pauses Juno 1 s ("mrrp!"); nobody falls, nothing breaks. | `lib/engine/engine.dart` cat bump = short stop only; no damage, health or fail animation in `lib/game/board_painter.dart`; a lost sitting shows a Receipt, nothing more. Scan of `lib/` and `tool/` for blood/kill/die/death/gun/knife: no hits. |
| 2 | Scary or horrifying images or sounds? | **NO** | Bright café on sunny rooftops; soft synth sounds; a huff is a small puff cloud. | Contact sheet: smiling guests, food, tables, cat, sachets. `tool/make_sfx.py`: paper tick, pencil scratch, plate clink, "ding", friendly bus horn, "mrrp" chirp, rubber stamp, marimba jingle, gentle 3-note "lose" fall; no stingers, screams or sudden loud sounds (peaks soft-kneed). |
| 3 | Sexual content, nudity or revealing attire? | **NO** | Simple round characters in ordinary café clothes and aprons. | `guest_0..5.png`: jumpers, hoodies, scarves, cardigans; `juno_*.png`: full uniform with apron. No romance or suggestive text. |
| 4 | Gambling (real, simulated, themed, loot boxes)? | **NO** | No random rewards, wheels, boxes or betting. Locker items have fixed prices in beans earned by play. The Daily Board twist is fixed by the date, not a draw the player triggers. | `lib/data/locker_items.dart`: fixed prices; `lib/state/daily.dart`: twist seeded from the date; no spin, chest, mystery or bet anywhere in `lib/`. Sachets have fixed conditions (`lib/data/sachets.dart`). |
| 5 | Offensive language? | **NO** | Copy sheet (GDD §9) only; "hmph…" is the strongest word. | Word scan of all strings in `lib/` and the listing: no profanity or slurs; strongest word "hmph…". |
| 6 | Drugs, alcohol or tobacco? | **NO** | The café serves coffee, pastries, noodles, soup, fruit, toast and cake. The speed pickup is a "Quick Cup" (coffee cup), never a "shot"; no bar, wine, beer or smoking anywhere. | Dishes: cake, croissant, fruit cup, noodles, soup, toast. The "dessert bar" on Harbor Deck is a cake stall (`dessert_bar.png` shows a cake under a striped awning). Scan for wine/beer/alcohol/cocktail/smoke/cigar/drug/pill: no hits. |
| 7 | Crude humour about bodily functions? | **NO** | None. | No such art, sound or text found. |
| 8 | Digital purchases, cash-convertible rewards or NFTs? | **NO** | No in-app purchases, no ads, no real money. "Beans" are an in-game score/currency only. | `pubspec.yaml` dependencies: `audioplayers`, `shared_preferences` only; no billing, ads or crypto packages. Locker "Buy" spends earned beans only (`lib/state/progress_store.dart` `buyUpgrade`/`buyApron`). |
| 9 | User communication? | **NO** | Single player, offline, no sharing. | No network code, no share intents, no chat; release manifest has no INTERNET permission. |
| 10 | Shares precise location? | **NO** | No location, no permissions, no network. | `android/app/src/main/AndroidManifest.xml`: no `<uses-permission>`; no location packages. |
| 11 | Nazi symbols or propaganda? | **NO** | None. | Every image on the contact sheet and the icon checked: no flags, insignia or symbols beyond café objects. |
| 12 | Distortion of Korean historical facts / anti-national acts? | **NO** | No history or nations depicted. | No historical or national content in art, text or story. |
| 13 | Advocacy of terrorism? | **NO** | None. | No such objectives, text or imagery. |
| 14 | Realistic crime descriptions or techniques? | **NO** | None; guests who wait too long simply leave, nobody "dines and dashes". | Scan for steal/thief/crime: only a code comment about audio focus ("steal focus") in `lib/audio/sound.dart`. Guests leave with a "huff" puff. |

Data: offline only, no analytics, no accounts, no permissions in the release
manifest; progress in `shared_preferences` on the device.

Fixed during audit: nothing needed changing.
