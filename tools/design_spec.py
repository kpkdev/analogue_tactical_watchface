"""Shared layout and artwork measurements for the Analogue Tactical face.

All coordinates are in the 1024x1024 design space of the supplied reference
artwork.  The watch builds use the same design at five native screen sizes.
"""

from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
DESIGN = 1024.0
SCREEN_WIDTHS = (454, 416, 260, 280, 466)
DEFAULT_WIDTH = 454


def resource_dir(width):
    """Directory holding the artwork/fonts for a given screen width."""
    return ROOT / ("resources" if width == DEFAULT_WIDTH else "resources-%d" % width)


# Rectangles that contain only the four pieces of live text.  They stay inside
# their frames/rings so the static artwork (date-window border, sub-dial ring,
# sun icon, battery icon) is untouched.
CLEAN_REGIONS = {
    "date": (636, 484, 819, 545),
    "utc": (436, 664, 589, 716),
    "battery": (503, 727, 584, 763),
    "sun": (386, 369, 651, 408),
}
CLEAN_THRESHOLD = 32
CLEAN_DILATE = 9

# The dense outer minute-track bezel (fine tick ring plus its rim blocks)
# sits outside this radius in the 1024px source.  Everything inside — hour
# dots, numeral ring, reticle and sub-dial — stays untouched.  The soft edge
# is applied in build_art.py before the high-quality downscale.
OUTER_BEZEL_CUT_RADIUS = 459.0
OUTER_BEZEL_FEATHER = 1.5
FILL_SCALE = DESIGN / (2.0 * OUTER_BEZEL_CUT_RADIUS)


# Text geometry for the live fields.  These are the pixel sizes of the Garmin
# Roboto Condensed system vector font used at each target screen.
TEXT = {
    "date": {
        "id": "DateFont",
        "center": (750.71, 514.23),
        "chars": "ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789 -:.%/",
    },
    "utc": {
        "id": "UtcFont",
        "center": (512.0, 711.11),
        "chars": "0123456789:",
    },
    "sun": {
        "id": "SunFont",
        "center": (518.69, 374.24),
        "chars": "ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789: -.%/",
    },
    "battery": {
        "id": "BatteryFont",
        "center": (545.46, 771.35),
        "chars": "0123456789%",
    },
}


# preview pixel size of the Garmin Roboto Condensed system vector font
FONT_METRICS = {
    1024: {
        "date": 72,
        "utc": 77,
        "sun": 59,
        "battery": 59,
    },
    454: {
        "date": 32,
        "utc": 34,
        "sun": 26,
        "battery": 26,
    },
    466: {
        "date": 33,
        "utc": 35,
        "sun": 27,
        "battery": 27,
    },
    416: {
        "date": 29,
        "utc": 31,
        "sun": 24,
        "battery": 24,
    },
    260: {
        "date": 18,
        "utc": 19,
        "sun": 15,
        "battery": 15,
    },
    280: {
        "date": 20,
        "utc": 21,
        "sun": 16,
        "battery": 16,
    },
}


# The hand artwork is already in its 1024-space orientation.  Crops must be
# square, centred on the dial pivot and at least as large as the hand's
# maximum radius: a tight crop is clipped by drawBitmap2 as soon as the hand
# rotates.  Radii include the alpha>2 extent plus a small filtering margin.
# Angles are clockwise from 12 o'clock.
HANDS = {
    "hour": {
        "id": "HourHand",
        "file": "hour_hand.webp",
        "crop": (244, 244, 780, 780),
        "base_angle": 350.0,
    },
    "minute": {
        "id": "MinuteHand",
        "file": "minute_hand.webp",
        "crop": (100, 100, 924, 924),
        "base_angle": 126.0,
    },
    "second": {
        "id": "SecondHand",
        "file": "second_hand.webp",
        "crop": (80, 80, 944, 944),
        "base_angle": 270.0,
    },
}


def scaled(value, width):
    """Scale a design-space length to a screen width (rounded to pixels)."""
    return max(1, int(round(float(value) * width / DESIGN)))


def scaled_float(value, width):
    return float(value) * width / DESIGN


# Rectangular bright area inside the battery icon (design coordinates).  The
# supplied icon is drawn full; lower battery values mask the unused part.
BATTERY_FILL = (454, 736, 488, 754)
BATTERY_BG = (8, 10, 7)
