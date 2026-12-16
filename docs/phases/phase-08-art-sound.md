# Phase 08 — Art, sound and icon

- **Status:** done — tool/make_art.py (90 images + assets/art/manifest.json + docs/art_contact_sheet.png), tool/make_sfx.py (14 sfx @44.1 kHz + 2 music loops @22.05 kHz, 104 bpm, 10 bars = 23.08 s), tool/make_store_art.py (icon + store/feature_graphic.png); launcher icons generated
- **Depends on:** 1
- **Can run in parallel with:** 2, 5

## What
`tool/make_art.py` (Pillow) for every image in DESIGN_LANGUAGE "Art style",
`tool/make_sfx.py` for every sound in "Sound style", `tool/make_store_art.py`
for the adaptive launcher icon (and later store art), run
`dart run flutter_launcher_icons`; contact sheet `docs/art_contact_sheet.png`.

## Scope
- Palette only from DESIGN_LANGUAGE; two-ink misregistration; paper grain.
- File names exactly as listed (phase 4 loads them by name; also write
  `assets/art/manifest.json` listing every file with pixel size).
- Sounds as WAV under `assets/sfx/`; loops seamless.
- Icon per DESIGN_LANGUAGE "Launcher icon"; delete template launcher XMLs first.
- Touch only `tool/`, `assets/art`, `assets/sfx`, launcher icon outputs,
  and the `flutter_launcher_icons` block / asset entries in `pubspec.yaml`.

## Verify
Scripts run clean; contact sheet looked at; icons present in every mipmap.
