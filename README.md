# Analogue Tactical

A Garmin Connect IQ watch face for the fēnix 8 family, built from the supplied
1024×1024 reference artwork. The dial, chapter ring, markers, numerals,
iconography, footer and wordmark are the original artwork rather than a
procedural approximation.

![Analogue Tactical preview](docs/preview.png)

The fēnix 8 Solar (MIP) builds use a warm monochrome rendition of the same
artwork:

![Monochrome Solar MIP preview](docs/preview-mip.png)

## Design

- **Exact artwork** — the supplied base dial is used as the background, so the
  textured dial, index dots, reticle, sun icon, date window and static
  lettering all match the reference. The old 6 o'clock sub-dial was removed
  from the artwork. The busy outer minute-track bezel
  (fine tick ring and outer rim blocks) has been removed from the artwork.
  The remaining dial is then scaled back up from the 918px cut-out to fill
  the full screen; live text, hand sprites and hit areas scale with it.
- **Corrected 24-hour label** — the supplied ring had `18` above the 7
  where it should read `19`; the production background now uses the matching
  `9` glyph from the large numeral 9 in the same artwork.
- **Live values** — the date, selected sub-dial complication and next sun event
  are redrawn with Garmin's built-in **Roboto Condensed**
  Bold system vector font. Its size is fitted to the reference lettering
  at each screen resolution, giving the small complication text enough weight.
- **Supplied hands** — hour, minute and second hands are the supplied alpha
  artwork in rotation-safe square crops centred on the dial pivot, so the
  full hand shape survives every rotation angle. Downscaling uses
  premultiplied alpha, and the MIP (260/280px) sprites use a clean solid
  alpha edge before bilinear rotation, avoiding speckles from quantised
  partial alpha while keeping the rotated edges smooth. On those 64-colour
  MIP displays the hand bitmaps also disable Floyd–Steinberg dithering and
  use midtone blends along the outer silhouette and lume border before the
  monochrome pass instead of a two-tone stair step. Their base angles were
  measured from the artwork.
- **Live hands** — hour/minute/second angles follow the watch clock; the second
  hand runs at 1 Hz. The supplied artwork is not rotated or repainted by hand.
- **Sun readout** — reads the Connect IQ sunrise/sunset complications and
  shows whichever event is next. If no value is available yet it draws
  `SUNSET --:--` in the same lettering.
- **Configurable complications** — the date window, sub-dial and sun row
  are three native watch-face editor complication slots. Their defaults are
  the original date, Battery and next-sun-event readout.
- **Lowest complication in sunrise style** — the old sub-dial ring is gone.
  The lowest complication is drawn in the same style as the sunrise readout
  at the top: the complication name on one centred row and its value on the
  next, in the same font, size and ink. Its hit area covers the old sub-dial
  box.
- **24-hour ring: Dim / Off** — the inner 24-hour ring is dimmed by default
  (55 % luminance on AMOLED, mid-grey on the MIP monochrome ramp) and can be
  turned off entirely. `build_art.py` generates a background for each option;
  only the selected one is loaded. The setting is available in the phone
  settings and the on-watch tap menu.

The supplied reference and source layers are kept in [`art_source/`](art_source)
and are not packaged; only the generated, screen-sized resources are compiled
into the watch face.

## MIP monochrome palette

The AMOLED builds (416/454px) retain the supplied colour artwork. The two
fēnix 8 Solar MIP builds (260/280px) instead use one warm ivory-to-charcoal
luminance ramp:

- the dial's main numerals, markers and hands use the bright warm-ivory end;
- the secondary 24-hour numerals and fine details settle into a mid grey;
- the former red second-hand tip maps to the brightest off-white, keeping it
  readable by brightness rather than hue; and
- the textured background stays near-black, preserving the original depth.

Live values use the matching ink `#E2DCC7`. `tools/build_art.py` applies
this conversion only to the 260/280
resources, and `tools/render_mockup.py` uses the same text and background
colours for those sizes. The MIP preview above is a 2× upscale of the 280px
mockup shown at `11:20:43` so the second hand is clear of the 9 marker.

## Supported devices

| Device | Screen | Resource folder |
| --- | ---: | --- |
| fēnix 8 43 mm (`fenix843mm`) | 416×416 AMOLED | `resources-416/` |
| fēnix 8 47 mm (`fenix847mm`) | 454×454 AMOLED | `resources/` |
| fēnix 8 Pro 47 mm (`fenix8pro47mm`) | 454×454 AMOLED | `resources/` |
| fēnix 8 Solar 47 mm (`fenix8solar47mm`) | 260×260 MIP | `resources-260/` |
| fēnix 8 Solar 51 mm (`fenix8solar51mm`) | 280×280 MIP | `resources-280/` |
| fēnix 9 43 mm (`fenix943mm`) | 416×416 AMOLED | `resources-416/` |
| fēnix 9 47/51 mm (`fenix947mm`) | 454×454 AMOLED | `resources/` |
| fēnix 9 Pro 43 mm (`fenix9pro43mm`) | 416×416 AMOLED | `resources-416/` |
| fēnix 9 Pro 47 mm (`fenix9pro47mm`) | 454×454 AMOLED | `resources/` |
| fēnix 9 Pro 51 mm (`fenix9pro51mm`) | 466×466 AMOLED | `resources-466/` |
| fēnix 9 Pro Solar 47 mm (`fenix9prosolar47mm`) | 260×260 MIP | `resources-260/` |
| fēnix 9 Pro Solar 51 mm (`fenix9prosolar51mm`) | 280×280 MIP | `resources-280/` |
| Enduro 3 (`enduro3`) | 280×280 MIP | `resources-280/` |

`monkey.jungle` selects the native-resolution artwork/font folder per device.
All of these have the on-device watch face editor. On a watch without it
(fēnix 7 class), `loadWatchFaceConfig()` skips the editor and keeps the
default slots; those devices are not in the manifest yet.

## Build

The build script finds the newest Connect IQ SDK installed by the SDK
Manager on macOS, Linux or Windows (Git Bash).
Override it with `CONNECTIQ_SDK=/path/to/sdk` and the signing key with
`CONNECTIQ_DEVELOPER_KEY=/path/to/key.der` (default `../developer_key.der`)
if needed.

```sh
./build.sh
```

Outputs one signed `build/analogue-tactical-<device>.prg` per device in the
table above.

Package the store upload (one release `.iq` with every manifest product,
named after `version` in `manifest.xml`):

```sh
./build.sh --iq
```

Keep the same developer key for every release: an app signed with another key
cannot be published as an update.

Run the 47 mm variant in the simulator with the SDK's `monkeydo`:

```sh
monkeydo build/analogue-tactical-fenix847mm.prg fenix847mm
```

## Preview

Render a standalone mockup with the same artwork, hand angles and fitted
typography as the watch face:

```sh
python tools/render_mockup.py 1024 build/mockup_1024.png
python tools/render_mockup.py 454 build/mockup_454.png
```

The default sample state mirrors the reference (`11:20:45`, `THU 17`,
`BAT 98%`, `SUNSET 16:53`). Pass other values with `--time` (HH:MM[:SS]),
`--date`, `--battery` and `--sun`.

## Regenerating artwork and fonts

The generated resources are committed, so a normal build does not need
Python. To regenerate them from the source art (Python 3 with Pillow and
NumPy):

```sh
python tools/build_art.py   # cleaned base + cropped hands for all sizes
```

`tools/build_art.py` erases only the four sample value strings from the base
by fitting the local dial texture, then scales the artwork with Lanczos.
`tools/render_mockup.py` uses the same design spec; the offline preview uses
the bundled Roboto Condensed variable TTF at weight 700 to match Garmin's
RobotoCondensedBold system vector font.

The earlier procedural drawing code, extra themes and unrelated design options
were removed: the face is locked to the supplied design. Tapping the face opens
a small on-watch menu with **Second hand** (On / Off / On gesture) and
**24-hour ring** (Dim / Off); both are also exposed through the Connect IQ
phone settings.

## Second-hand modes

- **On** — show the second hand normally. On the fēnix 8 Solar MIP models,
  low-power partial updates keep it ticking every second; on the AMOLED
  models it is shown in high-power mode.
- **Off** — never draw the second hand.
- **On gesture** — draw the second hand only while the watch is in its
  high-power post-gesture/active period; it disappears on `onEnterSleep()`.
  On the Solar MIP builds the post-gesture window is also capped at 8 seconds
  (`MIP_GESTURE_MS`), the usual display timeout: Connect IQ does not expose
  the live MIP backlight state, and the high-power period can outlast the
  backlight. If the display timeout is shorter, `onEnterSleep()` still hides
  it immediately.

The on-watch option opens a three-item submenu. The Connect IQ phone
settings expose the same choice as a list. Existing installs that stored
the old boolean convenience setting are read as `true` = On and `false` = Off.

## Configurable complications

The fēnix 8 native **Edit Watch Face** editor exposes three data fields:

| Slot | Default selected type | Default display |
| --- | --- | --- |
| 1 — date window | Day of Week (`WEEKDAY_MONTHDAY`) | `THU 17` |
| 2 — lowest complication | Battery | `BAT` / `98%` (two rows) |
| 3 — sun row | Sunset | `SUNSET 16:53` / next sun event |

Every slot lists the built-in Garmin complication types. Choosing a different
type replaces that field: the date window shows the value, the lowest
complication shows its short label above its value in the sunrise style, and
the sun row shows its label and value on one line. The lowest complication is
always a single complication: its default Battery selection shows only the
battery percentage, with no UTC time mixed in.

The configuration uses the standard Connect IQ watch-face configuration API
(`resources/configs/watchface.xml`), so it works with the on-device editor
and the simulator's **File → Edit Watch Face** command. In edit mode the three
slot areas can be tapped to select them. In normal mode, tapping the face
still opens the small second-hand settings menu.

## Low-power mode

On AMOLED devices (where the screen requires burn-in protection), the
always-on layout is a separate screen: black background, only the 12/3/6/9
markers and thin hour/minute lines in a dim ink, no artwork or second hand.
The whole layout is nudged a few pixels on a 7x7 grid every minute. On MIP
devices the normal full face is kept. With the second hand set to **On**, the Solar MIP
models set a clip around the old/new second-hand positions, blit the cached
layer and draw only the second hand.

## Performance

`onLayout()` builds a full-screen `BufferedBitmap` cache of the artwork, the
three live text fields and the hour/minute hands. It is rebuilt only when the
minute changes, a complication callback fires, a setting changes or the face
enters/leaves sleep. `onUpdate()` blits the cache and draws only the second
hand; the low-power `onPartialUpdate()` does the same inside the second-hand
clip. The 1 Hz `Timer` was removed (the system already calls onUpdate once a
second in high power and once a minute in low power), settings are read once
via `AppBase.onStart` / `onSettingsChanged` (never from onUpdate), and
`fitText()` caches its fitted string per slot/value.

Simulator Watch Face Diagnostics on the fēnix 8 Solar 47 mm (low power,
second hand On): total time 52612 → 19313, execution 15638 → 7767, graphics
3486 → 106, display 33488 → 11440. See `docs/verification/README.md` for the
before/after screenshots, the AMOLED sleep capture and the 06:30 / 12:30
design captures.

## Font licence

The watch face uses Garmin's built-in Roboto Condensed Bold system vector font.
The offline preview bundles Roboto Condensed Regular and the variable-weight
Roboto Condensed TTF (set to Bold), licensed under the SIL Open Font License
1.1 — see
[`art_source/fonts/RobotoCondensed-OFL.txt`](art_source/fonts/RobotoCondensed-OFL.txt).
The originally supplied Barlow Condensed TTFs remain in `art_source/fonts/`
as design-reference material under their own OFL licence
([`art_source/fonts/OFL.txt`](art_source/fonts/OFL.txt)).

## Privacy

See [PRIVACY_POLICY.md](PRIVACY_POLICY.md). The short version: no data is
collected, stored, or transmitted. All sensor data stays on the watch.
