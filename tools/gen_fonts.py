#!/usr/bin/env python3
"""Generate Garmin Connect IQ bitmap fonts (AngelCode BMFont .fnt + PNG atlas)
from the Barlow Condensed TTFs in ~/Downloads/Barlow_Condensed.

Glyphs are rendered solid white with an alpha channel so the watch face can
tint them with dc.setColor(). Output lands in resources/fonts/ and is
registered by resources/fonts/fonts.xml (filter lists match the charset of
each font so the PRG only carries the glyphs the face draws).

Usage: gen_fonts.py <BarlowCondensedDir> [outDir]
"""
import os
import sys

from PIL import Image, ImageDraw, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
SRC = sys.argv[1] if len(sys.argv) > 1 else os.path.expanduser(
    "~/Downloads/Barlow_Condensed")
OUT = sys.argv[2] if len(sys.argv) > 2 else os.path.join(
    HERE, "..", "resources", "fonts")

# name, ttf file, pixel size, charset
FONTS = [
    ("hours_lg", "BarlowCondensed-Bold.ttf", 68, "0123456789"),
    ("ring_24h", "BarlowCondensed-SemiBold.ttf", 20,
     "ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789 "),
    ("telemetry", "BarlowCondensed-Medium.ttf", 16,
     "ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789:% "),
    ("dialtime", "BarlowCondensed-Medium.ttf", 26, "0123456789:"),
]

PAD = 1  # px padding between glyphs in the atlas (BMFont "spacing")


def build(name, ttf, size, chars):
    path = os.path.join(SRC, ttf)
    font = ImageFont.truetype(path, size)
    ascent, descent = font.getmetrics()
    line_height = ascent + descent

    entries = []
    shelf_items = []
    x = PAD
    y = PAD
    shelf_h = 0
    for ch in chars:
        if ch == " ":
            entries.append({"ch": ch, "id": 32, "x": 0, "y": 0, "w": 0,
                            "h": 0, "xoff": 0, "yoff": 0,
                            "adv": int(round(font.getlength(ch)))})
            continue
        bbox = font.getbbox(ch)  # anchor "la": origin at left/ascender
        x0, y0, x1, y1 = bbox
        w = max(0, x1 - x0)
        h = max(0, y1 - y0)
        if w == 0 or h == 0:
            continue
        mask = Image.new("L", (w, h), 0)
        ImageDraw.Draw(mask).text((-x0, -y0), ch, fill=255, font=font)
        shelf_items.append((ch, mask, w, h, x0, y0))
        if x + w + PAD > 512:  # wrap shelf
            y += shelf_h + PAD
            x = PAD
            shelf_h = 0
        entries.append({"ch": ch, "id": ord(ch), "x": x, "y": y, "w": w,
                        "h": h, "xoff": x0, "yoff": y0,
                        "adv": int(round(font.getlength(ch)))})
        x += w + PAD
        shelf_h = max(shelf_h, h)
    y += shelf_h + PAD
    atlas_w = max(e["x"] + e["w"] + PAD for e in entries)
    atlas_h = y

    img = Image.new("RGBA", (atlas_w, atlas_h), (255, 255, 255, 0))
    for e, item in zip([e for e in entries if e["w"] > 0], shelf_items):
        _, mask, w, h, x0, y0 = item
        # paste solid white RGB with the glyph mask as alpha channel
        img.paste((255, 255, 255, 255),
                  (e["x"], e["y"], e["x"] + w, e["y"] + h), mask)

    png_name = name + "_0.png"
    img.save(os.path.join(OUT, png_name))

    face = "Barlow Condensed " + os.path.splitext(os.path.basename(ttf))[0].replace("BarlowCondensed-", "")
    lines = []
    lines.append('info face="%s" size=%d bold=0 italic=0 charset="" unicode=1 '
                 'stretchH=100 smooth=1 aa=1 padding=0,0,0,0 spacing=1,1 outline=0'
                 % (face, size))
    lines.append('common lineHeight=%d base=%d scaleW=%d scaleH=%d pages=1 '
                 'packed=0 alphaChnl=1 redChnl=0 greenChnl=0 blueChnl=0'
                 % (line_height, ascent, atlas_w, atlas_h))
    lines.append('page id=0 file="%s"' % png_name)
    lines.append('chars count=%d' % len(entries))
    for e in entries:
        lines.append('char id=%d x=%d y=%d width=%d height=%d xoffset=%d '
                     'yoffset=%d xadvance=%d page=0 chnl=15'
                     % (e["id"], e["x"], e["y"], e["w"], e["h"], e["xoff"],
                        e["yoff"], e["adv"]))
    lines.append('kernings count=0')
    with open(os.path.join(OUT, name + ".fnt"), "w") as fh:
        fh.write("\n".join(lines) + "\n")
    print("%-10s %2dpx  %d glyphs  atlas %dx%d  lineHeight=%d base=%d"
          % (name, size, len(entries), atlas_w, atlas_h, line_height, ascent))


def main():
    if not os.path.isdir(OUT):
        os.makedirs(OUT)
    for spec in FONTS:
        build(*spec)


if __name__ == "__main__":
    main()
