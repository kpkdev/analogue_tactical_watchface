#!/usr/bin/env python3
"""Generate Barlow Condensed BMFont atlases for the live watch-face text.

The design uses Bold Barlow Condensed with extra letter spacing.  Each of the
four live fields gets its own font, sized/tracked in design pixels and then
scaled to every supported screen.  Glyphs are white-on-transparent so the
watch face tints them with Graphics.Dc.setColor().
"""

from pathlib import Path
import sys

from PIL import Image, ImageDraw, ImageFont

sys.path.insert(0, str(Path(__file__).resolve().parent))
import design_spec as D

FONT_SRC = D.ROOT / "art_source" / "fonts"
PAD = 1
ATLAS_WIDTH = 512

XML_HEADER = (
    '<?xml version="1.0"?>\n'
    '<resources xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" '
    'xsi:noNamespaceSchemaLocation="https://developer.garmin.com/downloads/connect-iq/resources.xsd">\n'
    '    <fonts>\n'
)


def build_font(field, spec, width, out_dir):
    weight, size, tracking = D.FONT_METRICS[width][field]
    ttf = FONT_SRC / ("BarlowCondensed-%s.ttf" % weight)
    font = ImageFont.truetype(str(ttf), size)
    ascent, descent = font.getmetrics()
    line_height = ascent + descent

    entries = []
    glyphs = []
    x = PAD
    y = PAD
    shelf_h = 0
    for ch in spec["chars"]:
        adv = int(round(font.getlength(ch))) + tracking
        if ch == " ":
            entries.append({"char": ch, "x": 0, "y": 0, "w": 0, "h": 0,
                            "xoff": 0, "yoff": 0, "adv": adv})
            continue
        x0, y0, x1, y1 = font.getbbox(ch)
        w = max(0, x1 - x0)
        h = max(0, y1 - y0)
        if w == 0 or h == 0:
            continue
        if x + w + PAD > ATLAS_WIDTH:
            x = PAD
            y += shelf_h + PAD
            shelf_h = 0
        mask = Image.new("L", (w, h), 0)
        ImageDraw.Draw(mask).text((-x0, -y0), ch, fill=255, font=font)
        entries.append({"char": ch, "x": x, "y": y, "w": w, "h": h,
                        "xoff": x0, "yoff": y0, "adv": adv})
        glyphs.append((x, y, mask))
        x += w + PAD
        shelf_h = max(shelf_h, h)

    atlas_w = 1
    for e in entries:
        atlas_w = max(atlas_w, e["x"] + e["w"] + PAD)
    atlas_h = max(1, y + shelf_h + PAD)
    img = Image.new("RGBA", (atlas_w, atlas_h), (255, 255, 255, 0))
    for gx, gy, mask in glyphs:
        img.paste((255, 255, 255, 255),
                  (gx, gy, gx + mask.width, gy + mask.height), mask)

    base_name = field
    png_name = base_name + "_0.png"
    img.save(out_dir / png_name)

    lines = [
        'info face="Barlow Condensed %s" size=%d bold=0 italic=0 charset="" '
        'unicode=1 stretchH=100 smooth=1 aa=1 padding=0,0,0,0 spacing=1,1 outline=0'
        % (weight, size),
        "common lineHeight=%d base=%d scaleW=%d scaleH=%d pages=1 packed=0 "
        "alphaChnl=1 redChnl=0 greenChnl=0 blueChnl=0"
        % (line_height, ascent, atlas_w, atlas_h),
        "page id=0 file=\"%s\"" % png_name,
        "chars count=%d" % len(entries),
    ]
    for e in entries:
        lines.append(
            "char id=%d x=%d y=%d width=%d height=%d xoffset=%d yoffset=%d "
            "xadvance=%d page=0 chnl=15"
            % (ord(e["char"]), e["x"], e["y"], e["w"], e["h"], e["xoff"],
               e["yoff"], e["adv"])
        )
    lines.append("kernings count=0")
    (out_dir / (base_name + ".fnt")).write_text("\n".join(lines) + "\n")
    print("  %-12s %2dpx track=%d  %d glyphs  atlas %dx%d"
          % (field, size, tracking, len(entries), atlas_w, atlas_h))


def write_fonts_xml(width):
    out_dir = D.resource_dir(width)
    entries = []
    for field, spec in D.TEXT.items():
        chars = spec["chars"].replace("&", "&amp;").replace('"', "&quot;")
        entries.append(
            '        <font id="%s" filename="%s.fnt" filter="%s" />'
            % (spec["id"], field, chars)
        )
    xml = XML_HEADER + "\n".join(entries) + "\n    </fonts>\n</resources>\n"
    (out_dir / "fonts").mkdir(parents=True, exist_ok=True)
    (out_dir / "fonts" / "fonts.xml").write_text(xml)


def main():
    for width in D.SCREEN_WIDTHS:
        target = D.resource_dir(width) / "fonts"
        target.mkdir(parents=True, exist_ok=True)
        print("%dpx fonts" % width)
        for field, spec in D.TEXT.items():
            build_font(field, spec, width, target)
        write_fonts_xml(width)
    print("font resources ready")


if __name__ == "__main__":
    main()
