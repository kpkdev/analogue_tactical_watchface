# Analogue Tactical

A mil-spec field watch face ("A-11" instrument DNA) for the Garmin fenix 8
family, built with the Connect IQ SDK (Monkey C). Flat matte charcoal dial,
warm pale-sand lume, muted taupe sub-text, one red accent on the seconds-hand
counterweight, gunmetal chapter ring, Barlow Condensed bitmap type, chunky
syringe hands, sun-event readout, date window and a UTC + battery sub-dial.

Everything is configurable **on the watch**: tap the face to open the settings
menu (the same settings are editable from the Connect IQ phone app).

## Settings (on-watch menu, tap the face)

| Setting             | Options                                          |
| ------------------- | ------------------------------------------------ |
| Theme               | Tactical lume / Stealth red / Stealth green / Arctic |
| 24-hour ring        | on / off (muted 13-24 ring + sunrise readout)     |
| Minute track        | on / off (chapter ring hashes + 05..60 numerals)  |
| Date window         | on / off (weekday + day at 3 o'clock)             |
| UTC sub-dial        | on / off (UTC time + battery at 6 o'clock)        |
| UTC offset          | -12 .. +14 hours                                  |
| Battery in sub-dial | on / off                                          |
| Second hand         | on / off (off = minute-only updates, saves power) |
| Designation text    | free text (TextPicker), default `STEALTH`         |
| Model code          | free text (TextPicker), default `BU13`            |

Settings are stored as application properties (`resources/properties/properties.xml`)
so they sync with the Connect IQ app on the phone as well.

## Low-power / AOD mode

On `onEnterSleep` the face repaints once in a dimmed state: seconds hand
hidden, lume pulled 45% toward the background, and only the hour/minute
hands, primary indices, date window and UTC sub-dial stay visible. Wake
restores the full face and resumes the 1 Hz tick (the tick itself stops when
the second hand is disabled).

## Layout / design notes

- Bitmap fonts: Barlow Condensed (SIL OFL, license in
  `resources/fonts/OFL-BarlowCondensed.txt`), baked to AngelCode BMFont
  atlases by `tools/gen_fonts.py` — `hours_lg` (Bold 40px, digits),
  `ring_24h` (SemiBold 17px, digits + caps), `telemetry` (Medium 15px,
  digits + caps + `:%` + space), `bezel_min` (Medium 12px, digits). Glyphs are
  white-on-transparent so `dc.setColor()` tints them; `filter` attributes in
  `resources/fonts/fonts.xml` keep the PRG small. System-font fallbacks are
  wired in case a device fails to load a bitmap font.
- Palette: bg `#10100F`, lume `#E4DFC8`, muted `#B9B3A1`, taupe `#8A8475`,
  dim `#55524A`, chapter ring `#1A1A18`, steel `#84898C`, red accent
  `#B83B2E`, hand borders `#0D0D0C`. Stealth red / green and arctic themes
  remap the same roles.
- The 24-hour ring skips the 15 slot when the date window is on and the 18
  slot when the UTC sub-dial is on, so numerals never collide with them.
- Sun readout uses `Complications.COMPLICATION_TYPE_SUNRISE/SUNSET`
  (requires the `ComplicationSubscriber` permission in the manifest) and
  shows whichever event comes next as `SUNRISE HH:MM` / `SUNSET HH:MM`.

## Structure

- `source/TacticalWatchFace.mc` — the face (drawing, sun/UTC/battery data, AOD)
- `source/SettingsMenu.mc` — on-watch Menu2 settings + property helpers
- `source/AnalogueTacticalApp.mc` — app entry, tap-to-open-settings delegate
- `resources/` — strings, properties, fonts (BMFont atlases), drawables
- `tools/gen_fonts.py` — regenerates the BMFont atlases from the Barlow
  Condensed TTFs (`python3 tools/gen_fonts.py <BarlowCondensedDir>`)
- `tools/render_mockup.py` — Pillow preview renderer mirroring the face
  geometry and the same font metrics
- `build/` — built `.prg` files and mockup previews (git-ignored)

## Build

Requires the Connect IQ SDK from the sibling `garmin-core` checkout
(`garmin-core/sdk/bin/monkeyc`) and its `developer_key.der`.

```sh
./build.sh          # builds all five fenix 8 variants into build/
```

Run one in the simulator:

```sh
../garmin-core/sdk/bin/monkeydo build/analogue-tactical-fenix847mm.prg fenix847mm
```

## Preview without a watch

```sh
python3 tools/render_mockup.py 1024 build/mockup.png lume   # or red/green/arctic
python3 tools/render_mockup.py 454 build/mockup_454.png lume 16:53:20
```

The renderer mirrors the geometry in `TacticalWatchFace.mc` (same radii,
fonts at 454px-scaled sizes, same palette), so it is a good visual check for
layout changes.

## Devices

fenix 8 43mm, fenix 8 47mm, fenix 8 Pro 47mm, fenix 8 Solar 47mm,
fenix 8 Solar 51mm (minApiLevel 5.1.0).

## Font license

Barlow Condensed (Patric King / Jeremy Tribby, Google Fonts) is licensed
under the SIL Open Font License 1.1 — see
`resources/fonts/OFL-BarlowCondensed.txt`.
