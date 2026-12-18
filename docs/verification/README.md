# Verification — analogue tactical face

Simulator: Connect IQ SDK 9.3.1, screenshots cropped at native device
resolution from the simulator window. Target devices were driven with the
clock frozen at the stated time through Simulation → Time Simulation.

## Watch Face Diagnostics (fenix 8 Solar 47 mm, low power, second hand On)

| | Total Time | Execution Time | Graphics Time | Display Time |
| --- | ---: | ---: | ---: | ---: |
| before | 52612 | 15638 | 3486 | 33488 |
| after | 19313 | 7767 | 106 | 11440 |

The dialog reports the low-power `onPartialUpdate()` average (in µs, as
commonly read by Garmin forum users). After the change the partial update
only sets the second-hand clip, blits the cached layer and draws the second
hand. The simulator's Watch Face Diagnostics dialog is disabled on AMOLED
devices and does not expose the high-power `onUpdate()` average; before the
change every high-power update rebuilt the whole face, after it is a cache
blit plus the second hand.

`before/diag_analog_solar47.png` and `after/diag_analog_solar47.png` are the
dialog captures.

## Screenshots

- `before/` — captured from `main` before any change.
- `after_perf/` — the tree at commit 8 (all items 1–8), before any design
  change, for an apples-to-apples comparison.
- `after/` — final tree including items 10–12.

Matched before/after captures at 06:30:00 on `fenix847mm` and
`fenix8solar51mm`: second hand On, Off and On gesture; plus the Solar 51 mm
low-power state and the AMOLED sleep/always-on state. The AMOLED always-on
screenshot is completely blank both before and after — the simulator applies
its >10 % lit-pixel burn-in guard to this artwork and reduces the display to
black; the state is pixel-identical.

Design captures at 06:30 and 12:30 on `fenix847mm` and `fenix8solar47mm` show
the relocated sub-dial clear of the hour/minute hands. (When the second hand
is On it still sweeps every angle once a minute, as a second hand should.)

Design-change images (items 11–12) can be regenerated with:

```sh
python tools/build_art.py
python tools/render_mockup.py 454 build/mockup_454.png --time 06:30 --no-seconds
```

## Final design revision

The `after/` design captures were refreshed after the final tweak: the
sub-dial ring was removed and the lowest complication is now drawn in the
sunrise style as two centred rows (name above value). `a847_1010.png` and
`a47_1010.png` show it unobstructed. The perf-state captures in
`after_perf/` are unchanged (they predate the design work).

## AMOLED always-on layout

When `System.getDeviceSettings().requiresBurnInProtection` is true and the
face is asleep, `onUpdate` clears to black and draws only the 12/3/6/9
markers plus thin hour/minute lines in dim ink; no dial artwork, cache or
second hand. The layout is nudged on a 7x7 pixel grid each minute.
`after/aod_a847_0630.png` and `after/aod_a847_0631.png` show two minutes.
On MIP (`requiresBurnInProtection` false) the normal low-power full face is
unchanged.
