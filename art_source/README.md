# Supplied source artwork

These files were supplied with the watch-face brief and are the design source
of truth. They are not compiled directly.

| File | Role |
| --- | --- |
| `face_base.webp` | 1024×1024 background dial without hands; the 24-hour marker above 7 is corrected from `18` to `19` (contains sample live values) |
| `hour_hand.webp` | 1024×1024 hour-hand layer in its supplied orientation |
| `minute_hand.webp` | 1024×1024 minute-hand layer in its supplied orientation |
| `second_hand.webp` | 1024×1024 second-hand layer in its supplied orientation |
| `reference.webp` | supplied full 1024×1024 reference composition |
| `fonts/BarlowCondensed-*.ttf` | originally supplied Barlow Condensed Regular, SemiBold and Bold (design reference only) |
| `fonts/OFL.txt` | Barlow Condensed SIL OFL 1.1 licence |
| `fonts/RobotoCondensed-Regular.ttf` | Roboto Condensed for the offline preview (matches the Garmin system vector font) |
| `fonts/RobotoCondensed-OFL.txt` | Roboto Condensed SIL OFL 1.1 licence |

`tools/build_art.py` builds the cleaned background and hand crops for each
screen size. The live watch-face text uses Garmin's built-in Roboto Condensed
system vector font; `tools/render_mockup.py` uses the bundled Roboto Condensed
TTF for a close offline match. The 1024×1024 reference is kept for visual
comparison only.

The supplied reference still shows the original `18` at that 24-hour marker;
the production background corrects it to `19` using the matching 9 glyph from
the large numeral 9 in the same artwork.
