#!/usr/bin/env python3
"""Preview renderer for the Analogue Tactical watch face.

Mirrors the geometry of source/TacticalWatchFace.mc with Pillow, using the
same Barlow Condensed bitmap-font metrics (baked sizes are for a 454px dial,
so previews scale them by size/454) and the same palette. Usage:

    render_mockup.py [size_px] [out.png] [theme] [HH:MM:SS]

theme: lume (default) | red | green | arctic
"""
import math
import os
import sys

from PIL import Image, ImageDraw, ImageFont

S = int(sys.argv[1]) if len(sys.argv) > 1 else 1024
OUT = sys.argv[2] if len(sys.argv) > 2 else "mockup.png"
THEME = sys.argv[3] if len(sys.argv) > 3 else "lume"
TIME = sys.argv[4] if len(sys.argv) > 4 else "10:09:38"

SRC = os.path.expanduser("~/Downloads/Barlow_Condensed")
K = S / 454.0  # bitmap fonts are baked for a 454px dial


def font(name, size):
    path = os.path.join(SRC, name)
    if os.path.exists(path):
        return ImageFont.truetype(path, max(6, int(round(size * K))))
    return ImageFont.load_default()


# palette mirrored from TacticalWatchFace.mc applyTheme()
THEMES = {
    "lume":   dict(bg=(20, 20, 19), pri=(220, 216, 196), tan=(199, 154, 107),
                   mut=(138, 132, 117), dim=(85, 88, 91), body=(74, 78, 82),
                   stl=(132, 137, 140), red=(184, 59, 46)),
    "red":    dict(bg=(18, 13, 12), pri=(216, 72, 58), tan=(168, 87, 76),
                   mut=(138, 74, 66), dim=(87, 56, 50), body=(78, 58, 54),
                   stl=(138, 106, 100), red=(216, 72, 58)),
    "green":  dict(bg=(11, 16, 12), pri=(83, 201, 110), tan=(74, 138, 92),
                   mut=(74, 122, 85), dim=(51, 82, 60), body=(58, 74, 62),
                   stl=(110, 138, 118), red=(83, 201, 110)),
    "arctic": dict(bg=(14, 17, 20), pri=(242, 245, 247), tan=(169, 182, 189),
                   mut=(141, 151, 156), dim=(90, 100, 105), body=(74, 82, 88),
                   stl=(154, 164, 170), red=(184, 59, 46)),
}
C = THEMES.get(THEME, THEMES["lume"])

img = Image.new("RGB", (S, S), C["bg"])
d = ImageDraw.Draw(img)
cx = cy = S / 2
R = S / 2

F_HOURS = font("BarlowCondensed-Bold.ttf", 68)
F_RING = font("BarlowCondensed-SemiBold.ttf", 20)
F_TELE = font("BarlowCondensed-Medium.ttf", 16)
F_DIAL = font("BarlowCondensed-Medium.ttf", 26)


def pol(r, deg):
    a = math.radians(deg)
    return (cx + r * math.sin(a), cy - r * math.cos(a))


# ---- minute hash ring: fine grey hashes, lume bars every 5 minutes
for m in range(60):
    major = m % 5 == 0
    r0, r1 = R * (0.885 if major else 0.900), R * (0.970 if major else 0.965)
    d.line([pol(r0, m * 6), pol(r1, m * 6)],
           fill=C["pri"] if major else C["dim"],
           width=max(2, int(S * 0.014)) if major else max(1, int(S * 0.006)))

# ---- hour markers: triangle + flanking dots at 12, dots, batons at 3/6/9
tw = R * 0.070
d.polygon([(cx - tw, cy - R * 0.790), (cx + tw, cy - R * 0.790), (cx, cy - R * 0.900)],
          fill=C["pri"])
dot_r = max(2, R * 0.028)
for deg in (-5.5, 5.5, 30, 60, 120, 150, 210, 240, 300, 330):
    x, y = pol(R * (0.880 if abs(deg) == 5.5 else 0.860), deg)
    d.ellipse([x - dot_r, y - dot_r, x + dot_r, y + dot_r], fill=C["pri"])
for h in (3, 6, 9):
    d.line([pol(R * 0.780, h * 30), pol(R * 0.940, h * 30)], fill=C["pri"],
           width=max(3, int(S * 0.020)))

# ---- hour numerals
for h in range(1, 13):
    x, y = pol(R * 0.680, h * 30)
    d.text((x, y), str(h), font=F_HOURS, fill=C["pri"], anchor="mm")

# ---- 24h ring (3 o'clock slot belongs to the date window, 6 to the sub-dial)
for h in range(0, 12):
    if h in (3, 6):
        continue
    v = 24 if h == 0 else h + 12
    x, y = pol(R * 0.500, h * 30)
    d.text((x, y), str(v), font=F_RING, fill=C["tan"], anchor="mm")

# ---- sunrise marker + next-event readout
sy = cy - R * 0.370
sr = S * 0.020
d.ellipse([cx - sr, sy - sr, cx + sr, sy + sr], fill=C["tan"])
d.rectangle([cx - sr - 1, sy, cx + sr + 1, sy + sr + 2], fill=C["bg"])
d.line([cx - sr * 2.2, sy, cx + sr * 2.2, sy], fill=C["tan"], width=max(1, int(S * 0.005)))
d.line([cx, sy - sr - S * 0.012, cx, sy - sr - 1], fill=C["tan"], width=max(1, int(S * 0.005)))
d.line([cx - sr * 1.5, sy - sr * 0.9, cx - sr * 0.9, sy - sr * 0.5], fill=C["tan"],
       width=max(1, int(S * 0.005)))
d.line([cx + sr * 1.5, sy - sr * 0.9, cx + sr * 0.9, sy - sr * 0.5], fill=C["tan"],
       width=max(1, int(S * 0.005)))
d.text((cx, cy - R * 0.245), "SUNSET 16:53", font=F_TELE, fill=C["pri"], anchor="mm")

# ---- centre reticle: quadrant arcs + crosshair arms
lw = max(1, int(S * 0.003))
for q in (45, 135, 225, 315):
    d.arc([cx - R * 0.17, cy - R * 0.17, cx + R * 0.17, cy + R * 0.17],
          start=q - 20, end=q + 20, fill=C["dim"], width=lw)
d.line([cx, cy - R * 0.050, cx, cy - R * 0.130], fill=C["dim"], width=lw)
d.line([cx, cy + R * 0.050, cx, cy + R * 0.170], fill=C["dim"], width=lw)
d.line([cx + R * 0.050, cy, cx + R * 0.240, cy], fill=C["dim"], width=lw)
d.line([cx - R * 0.050, cy, cx - R * 0.440, cy], fill=C["dim"], width=lw)

# ---- date window at 3 o'clock
wW, wH = R * 0.37, R * 0.12
wcx = cx + R * 0.43
d.rectangle([wcx - wW / 2, cy - wH / 2, wcx + wW / 2, cy + wH / 2], fill=C["bg"],
            outline=C["dim"], width=max(1, int(S * 0.003)))
d.text((wcx, cy), "THU 17", font=F_RING, fill=C["pri"], anchor="mm")

# ---- UTC sub-dial at 6 o'clock
scy, sr2 = cy + R * 0.36, R * 0.19
d.ellipse([cx - sr2, scy - sr2, cx + sr2, scy + sr2], outline=C["dim"], width=lw)
d.text((cx, scy - sr2 * 0.55), "UTC", font=F_TELE, fill=C["pri"], anchor="mm")
d.text((cx, scy), "09:20", font=F_DIAL, fill=C["pri"], anchor="mm")
by = scy + sr2 * 0.55
bw, bh = S * 0.045, S * 0.022
bx = cx - S * 0.075
d.rectangle([bx, by - bh / 2, bx + bw, by + bh / 2], outline=C["pri"], width=1)
d.rectangle([bx + bw, by - bh / 4, bx + bw + S * 0.006, by + bh / 4], fill=C["pri"])
d.rectangle([bx + 1, by - bh / 2 + 1, bx + 1 + (bw - 3) * 0.98, by + bh / 2 - 1], fill=C["pri"])
d.text((bx + bw + S * 0.055, by), "98%", font=F_TELE, fill=C["pri"], anchor="mm")

# ---- lower flavour text, bent along the dial arc, + wordmark
def curved_text(cx_, cy_, r, theta_c, text, font, fill):
    """Draw text along an arc of radius r centred at dial angle theta_c
    (degrees clockwise from 12), glyphs rotated tangent to the arc."""
    n = len(text)
    step = math.degrees(font.size * 0.62 / r)
    for i, ch in enumerate(text):
        th = theta_c + ((n - 1) / 2 - i) * step
        a = math.radians(th)
        x = cx_ + r * math.sin(a)
        y = cy_ - r * math.cos(a)
        g = Image.new("RGBA", (font.size * 3, font.size * 3), (0, 0, 0, 0))
        gd = ImageDraw.Draw(g)
        gd.text((g.width // 2, g.height // 2), ch, font=font, fill=fill, anchor="mm")
        g = g.rotate(180 - th, expand=True, resample=Image.BICUBIC)
        img.paste(g, (int(x - g.width / 2), int(y - g.height / 2)), g)


curved_text(cx, cy, R * 0.80, 190, "BU13", F_TELE, C["mut"])
curved_text(cx, cy, R * 0.80, 166, "STEALTH", F_TELE, C["mut"])
wm_path = os.path.join(os.path.dirname(os.path.abspath(__file__)),
                       "..", "resources", "drawables", "garmin_wordmark.png")
if os.path.exists(wm_path):
    wm = Image.open(wm_path).convert("RGBA")
    ww = S * 0.15
    wm = wm.resize((int(ww), int(ww * wm.height / wm.width)))
    tint = Image.new("RGBA", wm.size, C["mut"] + (255,))
    tint.putalpha(wm.split()[3])
    img.paste(tint, (int(cx - ww / 2), int(cy + R * 0.95 - wm.height / 2)), tint)

# ---- hands: gunmetal body + lume inlay; needle seconds hand
hh, mm, ss = (int(v) for v in TIME.split(":"))


def hand(angle, length, tail, neck_w, neck_at, sh_w, sh_at, tip,
         in_neck_w, in_neck_at, in_sh_w, in_tip):
    a = math.radians(angle)
    cs, sn = math.cos(a), math.sin(a)
    body = [(-neck_w, tail), (-neck_w, -neck_at), (-sh_w, -sh_at), (0, -tip),
            (sh_w, -sh_at), (neck_w, -neck_at), (neck_w, tail)]
    lume = [(-in_neck_w, -in_neck_at), (-in_sh_w, -sh_at), (0, -in_tip),
            (in_sh_w, -sh_at), (in_neck_w, -in_neck_at)]
    for pts, fill in ((body, C["body"]), (lume, C["pri"])):
        world = [(cx + x * cs - y * sn, cy + x * sn + y * cs) for x, y in pts]
        d.polygon(world, fill=fill)


hand((hh % 12 + mm / 60.0) * 30, R * 0.52, R * 0.06, S * 0.013, R * 0.156,
     S * 0.030, R * 0.322, R * 0.52, S * 0.002, R * 0.16, S * 0.024, R * 0.45)
hand((mm + ss / 60.0) * 6, R * 0.77, R * 0.06, S * 0.010, R * 0.23,
     S * 0.020, R * 0.46, R * 0.77, S * 0.002, R * 0.24, S * 0.015, R * 0.66)

# seconds hand: grey needle, lume insert, red tip, grey counterweight wedge
a = math.radians(ss * 6)
cs, sn = math.cos(a), math.sin(a)


def pt(r):
    return (cx + r * sn, cy - r * cs)


w0, w1 = S * 0.006, S * 0.012
wedge = [(cx - w0 * cs + R * 0.05 * sn, cy - w0 * sn - R * 0.05 * cs),
         (cx - w1 * cs + R * 0.23 * sn, cy - w1 * sn - R * 0.23 * cs),
         (cx + w1 * cs + R * 0.23 * sn, cy + w1 * sn - R * 0.23 * cs),
         (cx + w0 * cs + R * 0.05 * sn, cy + w0 * sn - R * 0.05 * cs)]
d.polygon(wedge, fill=C["stl"])
d.line([pt(-R * 0.06), pt(R * 0.84)], fill=C["stl"], width=max(1, int(S * 0.005)))
la, lb = pt(R * 0.54), pt(R * 0.62)
d.line([la, lb], fill=C["pri"], width=max(2, int(S * 0.012)))
ra, rb = pt(R * 0.64), pt(R * 0.84)
d.line([ra, rb], fill=C["red"], width=max(2, int(S * 0.006)))

hub = S * 0.032
d.ellipse([cx - hub, cy - hub, cx + hub, cy + hub], fill=C["body"])
d.ellipse([cx - S * 0.016, cy - S * 0.016, cx + S * 0.016, cy + S * 0.016], fill=C["bg"])

img.save(OUT)
print("wrote", OUT)
