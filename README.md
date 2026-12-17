# Analogue Tactical

A tactical analogue watch face for the Garmin fenix 8 family, built with the
Connect IQ SDK (Monkey C). The design follows the reference art: black dial,
cream lume Arabic numerals, tan inner 24-hour ring with sunrise marker,
minute track with tan numerals, lume triangle/dots/bars, sword hands with a
red-tipped second hand, date window at 3 o'clock and a UTC + battery sub-dial
at 6 o'clock.

Everything is configurable **on the watch**: tap the face to open the settings
menu (the same settings are also editable from the Connect IQ phone app).

## Settings (on-watch menu, tap the face)

| Setting            | Options                                        |
| ------------------ | ---------------------------------------------- |
| Theme              | Tactical lume / Stealth red / Stealth green / Arctic |
| 24-hour ring       | on / off (tan 13-24 ring + sunrise marker)     |
| Minute track       | on / off (ticks + 05..60 numerals)             |
| Date window        | on / off (weekday + day at 3 o'clock)          |
| UTC sub-dial       | on / off (UTC time + battery at 6 o'clock)     |
| UTC offset         | -12 .. +14 hours                               |
| Battery in sub-dial| on / off                                       |
| Second hand        | on / off (off = minute-only updates, saves power) |
| Designation text   | free text (TextPicker), default `STEALTH`      |
| Model code         | free text (TextPicker), default `BU13`         |

Settings are stored as application properties (`resources/properties/properties.xml`)
so they sync with the Connect IQ app on the phone as well.

## Layout

- `source/TacticalWatchFace.mc` — the watch face (drawing + time/battery/UTC)
- `source/SettingsMenu.mc` — on-watch Menu2 settings + property helpers
- `source/AnalogueTacticalApp.mc` — app entry, tap-to-open-settings delegate
- `resources/` — strings, properties, launcher icon + GARMIN wordmark
- `tools/render_mockup.py` — Pillow preview renderer mirroring the face geometry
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
```

The renderer mirrors the geometry in `TacticalWatchFace.mc` (same radii,
fonts proportions and theme palettes), so it is a good visual check for
layout changes.

## Devices

fenix 8 43mm, fenix 8 47mm, fenix 8 Pro 47mm, fenix 8 Solar 47mm,
fenix 8 Solar 51mm (minApiLevel 5.1.0).
