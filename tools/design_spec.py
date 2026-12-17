"""Shared layout and artwork measurements for the Analogue Tactical face.

All coordinates are in the 1024x1024 design space of the supplied reference
artwork.  The watch builds use the same design at four native screen sizes.
"""

from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
DESIGN = 1024.0
SCREEN_WIDTHS = (454, 416, 260, 280)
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


# Text geometry and character sets for the live fields.  The actual font
# weight/size/tracking for each target screen is listed in FONT_METRICS below:
# those values were fitted directly against the reference rendered at that
# resolution (rasterization changes noticeably at 260-454px).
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


# weight, pixel size, extra tracking per glyph
FONT_METRICS = {
    1024: {
        "date": ("Regular", 68, 6),
        "utc": ("Regular", 76, 2),
        "sun": ("Regular", 50, 4),
        "battery": ("Regular", 46, 3),
    },
    454: {
        "date": ("Regular", 33, 1),
        "utc": ("Regular", 35, 1),
        "sun": ("Regular", 21, 2),
        "battery": ("Regular", 20, 1),
    },
    416: {
        "date": ("Regular", 26, 2),
        "utc": ("Regular", 28, 2),
        "sun": ("Regular", 21, 1),
        "battery": ("Regular", 17, 1),
    },
    260: {
        "date": ("Regular", 20, 0),
        "utc": ("Regular", 18, 1),
        "sun": ("Regular", 12, 1),
        "battery": ("Regular", 12, 0),
    },
    280: {
        "date": ("Regular", 19, 1),
        "utc": ("Regular", 19, 1),
        "sun": ("Regular", 13, 1),
        "battery": ("Regular", 12, 0),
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
