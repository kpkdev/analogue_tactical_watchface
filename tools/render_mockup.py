#!/usr/bin/env python3
"""Preview renderer for the Analogue Tactical watch face.

Mirrors the geometry of source/TacticalWatchFace.mc with Pillow so the
design can be checked on a desktop before flashing a build. Usage:

    render_mockup.py [size_px] [out.png] [theme]

theme: lume (default) | red | green | arctic
"""
import math
import sys

from PIL import Image, ImageDraw, ImageFont

S = int(sys.argv[1]) if len(sys.argv) > 1 else 1024
OUT = sys.argv[2] if len(sys.argv) > 2 else "mockup.png"
THEME = sys.argv[3] if len(sys.argv) > 3 else "lume"

THEMES = {
    "lume":   dict(bg=(6, 8, 6), pri=(232, 228, 208), acc=(199, 159, 110),
                   gry=(128, 132, 120), stl=(155, 161, 166), red=(192, 57, 43)),
    "red":    dict(bg=(10, 6, 5), pri=(226, 69, 58), acc=(163, 51, 39),
                   gry=(138, 74, 66), stl=(176, 135, 129), red=(226, 69, 58)),
    "green":  dict(bg=(5, 10, 6), pri=(76, 208, 106), acc=(46, 139, 71),
                   gry=(71, 119, 90), stl=(143, 184, 154), red=(76, 208, 106)),
    "arctic": dict(bg=(7, 9, 11), pri=(242, 245, 247), acc=(169, 182, 189),
                   gry=(141, 151, 156), stl=(185, 192, 196), red=(192, 57, 43)),
}
C = THEMES.get(THEME, THEMES["lume"])

img = Image.new("RGB", (S, S), C["bg"])
d = ImageDraw.Draw(img)
cx = cy = S / 2
R = S / 2


def pol(r, deg):
    a = math.radians(deg)
    return (cx + r * math.sin(a), cy - r * math.cos(a))


def font(path, size):
    try:
        return ImageFont.truetype(path, size)
    except OSError:
        return ImageFont.load_default()


F_NUM = font("/System/Library/Fonts/Supplemental/Futura.ttc", int(S * 0.075))
F_NUM2 = font("/System/Library/Fonts/Supplemental/Futura.ttc", int(S * 0.075))
F_MIN = font("/System/Library/Fonts/Helvetica.ttc", int(S * 0.026))
F_24 = font("/System/Library/Fonts/Helvetica.ttc", int(S * 0.024))
F_SMALL = font("/System/Library/Fonts/Helvetica.ttc", int(S * 0.028))
F_TINY = font("/System/Library/Fonts/Helvetica.ttc", int(S * 0.020))
try:
    F_NUM = ImageFont.truetype("/System/Library/Fonts/Supplemental/Futura.ttc", int(S * 0.072), index=1)
    F_NUM2 = F_NUM
except OSError:
    pass

# ---- minute track
for m in range(60):
    major = m % 5 == 0
    r0, r1 = R * (0.780 if major else 0.815), R * 0.855
    d.line([pol(r0, m * 6), pol(r1, m * 6)],
           fill=C["pri"] if major else C["gry"],
           width=max(2, int(S * 0.008)) if major else max(1, int(S * 0.003)))
for m in range(5, 61, 5):
    if m == 30:
        continue
    x, y = pol(R * 0.905, m * 6)
    lab = "60" if m == 60 else ("0%d" % m if m < 10 else str(m))
    d.text((x, y), lab, font=F_MIN, fill=C["acc"], anchor="mm")

# ---- hour markers
tw = S * 0.030
d.polygon([(cx - tw, cy - R * 0.690), (cx + tw, cy - R * 0.690), (cx, cy - R * 0.760)], fill=C["pri"])
for h in [1, 2, 4, 5, 7, 8, 10, 11, -9, 9]:
    x, y = pol(R * 0.720, h * 30)
    r = max(2, S * 0.020)
    d.ellipse([x - r, y - r, x + r, y + r], fill=C["pri"])
for h in [3, 6, 9]:
    d.line([pol(R * 0.692, h * 30), pol(R * 0.748, h * 30)], fill=C["pri"], width=max(3, int(S * 0.026)))

# ---- hour numerals
for h in range(1, 13):
    x, y = pol(R * 0.585, h * 30)
    d.text((x, y), str(h), font=F_NUM, fill=C["pri"], anchor="mm")

# ---- 24h ring + sunrise marker
for h in range(0, 12):
    if h == 3:
        continue
    v = 24 if h == 0 else h + 12
    x, y = pol(R * 0.440, h * 30)
    d.text((x, y), str(v), font=F_24, fill=C["acc"], anchor="mm")
sy = cy - R * 0.320
sr = S * 0.016
d.ellipse([cx - sr, sy - sr, cx + sr, sy + sr], fill=C["acc"])
d.rectangle([cx - sr - 2, sy, cx + sr + 2, sy + sr + 3], fill=C["bg"])
d.line([cx - sr * 2.2, sy, cx + sr * 2.2, sy], fill=C["acc"], width=max(1, int(S * 0.005)))
d.line([cx, sy - sr - S * 0.014, cx, sy - sr - 1], fill=C["acc"], width=max(1, int(S * 0.005)))
d.line([cx - sr * 1.5, sy - sr * 0.9, cx - sr * 0.9, sy - sr * 0.5], fill=C["acc"], width=max(1, int(S * 0.005)))
d.line([cx + sr * 1.5, sy - sr * 0.9, cx + sr * 0.9, sy - sr * 0.5], fill=C["acc"], width=max(1, int(S * 0.005)))

# ---- date window at 3 o'clock
wW, wH = R * 0.26, R * 0.12
wcx = cx + R * 0.42
d.rectangle([wcx - wW / 2, cy - wH / 2, wcx + wW / 2, cy + wH / 2], fill=C["bg"],
            outline=C["pri"], width=max(1, int(S * 0.004)))
d.text((wcx, cy), "THU 17", font=F_SMALL, fill=C["pri"], anchor="mm")

# ---- UTC sub-dial at 6 o'clock
scy, sr2 = cy + R * 0.32, R * 0.20
d.ellipse([cx - sr2, scy - sr2, cx + sr2, scy + sr2], outline=C["gry"], width=max(1, int(S * 0.004)))
d.text((cx, scy - sr2 * 0.55), "UTC", font=F_TINY, fill=C["pri"], anchor="mm")
d.text((cx, scy), "09:20", font=F_SMALL, fill=C["pri"], anchor="mm")
by = scy + sr2 * 0.55
bw, bh = S * 0.045, S * 0.024
bx = cx - S * 0.075
d.rectangle([bx, by - bh / 2, bx + bw, by + bh / 2], outline=C["pri"], width=max(1, int(S * 0.004)))
d.rectangle([bx + bw, by - bh / 4, bx + bw + S * 0.007, by + bh / 4], fill=C["pri"])
d.rectangle([bx + 2, by - bh / 2 + 2, bx + 2 + (bw - 4) * 0.98, by + bh / 2 - 2], fill=C["pri"])
d.text((bx + bw + S * 0.055, by), "98%", font=F_TINY, fill=C["pri"], anchor="mm")

# ---- footer text + wordmark
d.text((cx - R * 0.30, cy + R * 0.70), "BU13", font=F_TINY, fill=C["gry"], anchor="mm")
d.text((cx + R * 0.30, cy + R * 0.70), "STEALTH", font=F_TINY, fill=C["gry"], anchor="mm")
wm = Image.open(__file__.replace("render_mockup.py", "") +
                "../resources/drawables/garmin_wordmark.png").convert("RGBA")
wm = wm.resize((int(wm.width * S / 1024 * 1.6), int(wm.height * S / 1024 * 1.6)))
img.paste(wm, (int(cx - wm.width / 2), int(cy + R * 0.90 - wm.height / 2)), wm)

# ---- hands (10:09:38 like the reference)
def hand(angle, length, tail, wid, color):
    a = math.radians(angle)
    cs, sn = math.cos(a), math.sin(a)
    pts = [(-wid / 2, tail), (-wid * 0.32, -length * 0.6), (0, -length),
           (wid * 0.32, -length * 0.6), (wid / 2, tail)]
    world = [(cx + x * cs - y * sn, cy + x * sn + y * cs) for x, y in pts]
    d.polygon(world, fill=color)


hand(305, R * 0.42, R * 0.10, S * 0.036, (0, 0, 0))
hand(305, R * 0.42 - S * 0.004, R * 0.10, S * 0.036 - S * 0.008, C["pri"])
hand(53.8, R * 0.66, R * 0.10, S * 0.032, (0, 0, 0))
hand(53.8, R * 0.66 - S * 0.004, R * 0.10, S * 0.032 - S * 0.008, C["pri"])
a = math.radians(38 * 6)
tip = (cx + R * 0.74 * math.sin(a), cy - R * 0.74 * math.cos(a))
tail = (cx - R * 0.14 * math.sin(a), cy + R * 0.14 * math.cos(a))
red0 = (cx + R * 0.52 * math.sin(a), cy - R * 0.52 * math.cos(a))
d.line([tail, tip], fill=C["stl"], width=max(1, int(S * 0.006)))
d.line([red0, tip], fill=C["red"], width=max(1, int(S * 0.006)))
r = S * 0.030
d.ellipse([cx - r, cy - r, cx + r, cy + r], fill=C["bg"], outline=C["stl"], width=max(1, int(S * 0.004)))
d.ellipse([cx - S * 0.008, cy - S * 0.008, cx + S * 0.008, cy + S * 0.008], fill=C["pri"])

img.save(OUT)
print("wrote", OUT)
