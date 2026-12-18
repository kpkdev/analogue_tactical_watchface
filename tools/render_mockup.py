#!/usr/bin/env python3
"""Render a faithful offline preview of the artwork-driven watch face.

This uses the same artwork, hand angles and Garmin Roboto Condensed system
font sizes as the Monkey C watch face.  It is a preview tool, not the build
source: the packaged resources are already generated in resources*/.
The 260/280 MIP sizes use the same warm monochrome ink and background as the
packaged resources.

Usage:
    python tools/render_mockup.py [size] [out.png]
        [--time HH:MM[:SS]] [--date "THU 17"]
        [--battery 98] [--sun "SUNSET 16:53"] [--no-seconds]
"""

import argparse
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

sys.path.insert(0, str(Path(__file__).resolve().parent))
import design_spec as D

ART = D.ROOT / "art_source"
BUILD = D.ROOT / "build"
INK = (204, 209, 184)
MIP_INK = (226, 220, 199)
MIP_BG = (13, 13, 12)
BASE_1024 = BUILD / "face_base_clean_1024.png"


def text_mask(text, size):
    font = ImageFont.truetype(str(ART / "fonts" / "RobotoCondensed-Variable.ttf"), size)
    font.set_variation_by_axes([700])  # RobotoCondensedBold, matching the watch face
    width = int(font.getlength(text) + size * 2)
    height = size * 2
    canvas = Image.new("L", (max(1, width), max(1, height)), 0)
    draw = ImageDraw.Draw(canvas)
    draw.text((float(size) * 0.5, 0), text, font=font, fill=255)
    box = canvas.getbbox()
    if box is None:
        return Image.new("L", (1, 1), 0)
    return canvas.crop(box)


def paste_text(img, field, text, size, ink=INK):
    spec = D.TEXT[field]
    scale = size / D.DESIGN
    mask = text_mask(text, D.FONT_METRICS[size][field])
    color = Image.new("RGB", mask.size, ink)
    cx = int(round(spec["center"][0] * scale))
    cy = int(round(spec["center"][1] * scale))
    img.paste(color, (cx - mask.width // 2, cy - mask.height // 2), mask)


def paste_text_at(img, text, size, center, ink=INK):
    mask = text_mask(text, size)
    color = Image.new("RGB", mask.size, ink)
    img.paste(color, (int(round(center[0])) - mask.width // 2,
                       int(round(center[1])) - mask.height // 2), mask)


def load_background(size):
    if size == D.DESIGN:
        if not BASE_1024.exists():
            import build_art
            BUILD.mkdir(exist_ok=True)
            build_art.make_view_base(build_art.clean_base()).save(BASE_1024, optimize=True)
        return Image.open(BASE_1024).convert("RGB")
    path = D.resource_dir(size) / "drawables" / "face_base.png"
    if not path.exists():
        raise SystemExit("No generated artwork for %dpx (run tools/build_art.py)." % size)
    return Image.open(path).convert("RGB")


def load_hand_layer(name, size):
    """Return the cropped, screen-scaled hand and its pivot inside the bitmap."""
    spec = D.HANDS[name]
    if size == D.DESIGN:
        sprite = Image.open(ART / spec["file"]).convert("RGBA")
        x0, y0, x1, y1 = spec["crop"]
        sprite = sprite.crop((x0, y0, x1, y1))
        import build_art
        new_w = max(1, int(round(sprite.width * D.FILL_SCALE)))
        new_h = max(1, int(round(sprite.height * D.FILL_SCALE)))
        sprite = build_art.resize_rgba(sprite, new_w, new_h)
    else:
        sprite = Image.open(D.resource_dir(size) / "drawables" /
                            (name + "_hand.png")).convert("RGBA")
    # The rotation-safe crops are square and centred on the dial pivot.
    anchor = (sprite.width / 2.0, sprite.height / 2.0)
    return sprite, anchor


def draw_hand(dst, name, size, angle):
    spec = D.HANDS[name]
    sprite, anchor = load_hand_layer(name, size)
    delta = angle - spec["base_angle"]
    # PIL's positive angle is counter-clockwise; clock angles are clockwise.
    rotated = sprite.rotate(-delta, resample=Image.Resampling.BICUBIC,
                            center=anchor)
    px = int(round(size / 2.0 - anchor[0]))
    py = int(round(size / 2.0 - anchor[1]))
    dst.alpha_composite(rotated, (px, py))


def parse_time(value):
    parts = value.split(":")
    if len(parts) == 2:
        parts.append("0")
    if len(parts) != 3:
        raise SystemExit("--time must be HH:MM or HH:MM:SS")
    return tuple(int(p) for p in parts)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("size", nargs="?", type=int, default=1024)
    ap.add_argument("out", nargs="?", default="build/mockup.png")
    ap.add_argument("--time", default="11:20:45")
    ap.add_argument("--date", default="THU 17")
    ap.add_argument("--battery", type=int, default=98)
    ap.add_argument("--sun", default="SUNSET 16:53")
    ap.add_argument("--no-seconds", action="store_true")
    args = ap.parse_args()

    size = args.size
    scale = size / D.DESIGN
    ink = MIP_INK if size <= 280 else INK
    bg = MIP_BG if size <= 280 else D.BATTERY_BG
    img = load_background(size).convert("RGB")
    draw = ImageDraw.Draw(img)

    level = max(0, min(100, args.battery))
    if level < 98:
        x0, y0, x1, y1 = D.BATTERY_FILL
        bx0 = int(round(x0 * scale))
        bx1 = int(round(x1 * scale))
        by0 = int(round(y0 * scale))
        by1 = int(round(y1 * scale))
        used = int(round((bx1 - bx0) * level / 100.0))
        draw.rectangle((bx0 + used, by0, bx1, by1), fill=bg)

    paste_text(img, "date", args.date, size, ink)
    # The sub-dial is a single complication; show the default Battery selection.
    for x, y, w, h in ((460.69, 628.01, 102.62, 49.08),
                        (431.69, 745.13, 165.09, 50.2)):
        draw.rectangle((int(round(x * scale)), int(round(y * scale)),
                        int(round((x + w) * scale)), int(round((y + h) * scale))),
                       fill=bg)
    paste_text_at(img, "BAT", D.FONT_METRICS[size]["sun"],
                  (512.0 * scale, 681.99 * scale), ink)
    paste_text_at(img, "%d%%" % level, D.FONT_METRICS[size]["date"],
                  (512.0 * scale, 741.11 * scale), ink)
    paste_text(img, "sun", args.sun, size, ink)

    img = img.convert("RGBA")
    hh, mm, ss = parse_time(args.time)
    hour_angle = ((hh % 12) + mm / 60.0 + ss / 3600.0) * 30.0
    minute_angle = (mm + ss / 60.0) * 6.0
    second_angle = ss * 6.0

    draw_hand(img, "hour", size, hour_angle)
    draw_hand(img, "minute", size, minute_angle)
    if not args.no_seconds:
        draw_hand(img, "second", size, second_angle)

    out = Path(args.out)
    if not out.is_absolute():
        out = D.ROOT / out
    out.parent.mkdir(parents=True, exist_ok=True)
    img.convert("RGB").save(out)
    print("wrote %s (%dx%d) %s BAT %d%% %s" %
          (out, size, size, args.time, level, args.sun))


if __name__ == "__main__":
    main()
