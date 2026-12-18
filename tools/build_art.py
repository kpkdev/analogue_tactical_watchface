#!/usr/bin/env python3
"""Turn the supplied 1024px artwork into screen-ready drawable resources.

The reference artwork already contains every piece of static dial typography
and iconography.  We only remove the sample values that are live on the watch
(date, UTC time, battery percentage, sun readout), then scale the artwork to
each supported screen size.  Hands stay in their supplied orientation and are
cropped to their alpha bounds.
"""

import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageFilter

sys.path.insert(0, str(Path(__file__).resolve().parent))
import design_spec as D

ART = D.ROOT / "art_source"
BUILD = D.ROOT / "build"

XML_HEADER = (
    '<?xml version="1.0"?>\n'
    '<drawables xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" '
    'xsi:noNamespaceSchemaLocation="https://developer.garmin.com/downloads/connect-iq/resources.xsd">\n'
)


def clean_base():
    """Erase the four sample value strings from the dial artwork.

    Text pixels are replaced by a locally fitted background plane plus a
    resampled residual from the immediately surrounding art, so the dark dial
    texture and its slight gradient continue through the erased area.
    """
    src = Image.open(ART / "face_base.webp").convert("RGBA")
    black = Image.new("RGBA", src.size, (0, 0, 0, 255))
    flat = Image.alpha_composite(black, src).convert("RGB")
    arr = np.asarray(flat).astype(np.float64)
    rng = np.random.default_rng(0x4741524D)

    for name, (x0, y0, x1, y1) in D.CLEAN_REGIONS.items():
        reg = arr[y0:y1, x0:x1]
        bright = reg.max(axis=2) > D.CLEAN_THRESHOLD
        mask_img = Image.fromarray((bright * 255).astype("uint8"))
        mask = np.asarray(mask_img.filter(ImageFilter.MaxFilter(D.CLEAN_DILATE))) > 0
        yy, xx = np.indices(bright.shape)
        good = ~mask
        if int(good.sum()) < 16:
            raise RuntimeError("not enough background pixels in %s" % name)
        design = np.column_stack([np.ones(int(good.sum())), xx[good], yy[good]])
        for channel in range(3):
            vals = reg[:, :, channel][good]
            coef = np.linalg.lstsq(design, vals, rcond=None)[0]
            pred = coef[0] + coef[1] * xx + coef[2] * yy
            residual = vals - (coef[0] + coef[1] * xx[good] + coef[2] * yy[good])
            noise = residual[rng.integers(0, residual.size, size=bright.shape)]
            reg[:, :, channel][mask] = pred[mask] + noise[mask]
        arr[y0:y1, x0:x1] = np.clip(reg, 0, 255)
        print("cleaned %-7s %d px" % (name, int(mask.sum())))

    # Remove the busy outer bezel: the fine minute-tick ring and its outer
    # rim blocks live outside r≈459 design pixels.  Keep a soft edge so the
    # resulting clean dial downscales smoothly.
    yy, xx = np.indices(arr.shape[:2])
    rr = np.sqrt((xx - 511.5) ** 2 + (yy - 511.5) ** 2)
    fade = np.clip((D.OUTER_BEZEL_CUT_RADIUS - rr) / D.OUTER_BEZEL_FEATHER, 0.0, 1.0)
    arr *= fade[:, :, None]

    return Image.fromarray(arr.astype("uint8"))


def make_view_base(base):
    """Crop to the remaining dial circle and scale it to fill the 1024 view."""
    r = int(round(D.OUTER_BEZEL_CUT_RADIUS))
    dial = base.crop((512 - r, 512 - r, 512 + r, 512 + r))
    return dial.resize((int(D.DESIGN), int(D.DESIGN)), Image.Resampling.LANCZOS)


def resize_rgba(im, width, height, harden_alpha=False):
    """Premultiplied-alpha Lanczos resize, avoiding dark fringes on the hands."""
    arr = np.asarray(im.convert("RGBA")).astype(np.float64) / 255.0
    rgb = arr[:, :, :3] * arr[:, :, 3:4]
    alpha = arr[:, :, 3]
    rgb_im = Image.fromarray(np.uint8(np.clip(rgb * 255.0 + 0.5, 0, 255)))
    a_im = Image.fromarray(np.uint8(np.clip(alpha * 255.0 + 0.5, 0, 255)))
    rgb_r = np.asarray(rgb_im.resize((width, height), Image.Resampling.LANCZOS)).astype(np.float64) / 255.0
    a_r = np.asarray(a_im.resize((width, height), Image.Resampling.LANCZOS)).astype(np.float64) / 255.0
    if harden_alpha:
        # MIP displays quantise alpha hard; faint Lanczos edge pixels otherwise
        # appear as speckles around the rotating hand bitmaps.
        a_r = np.where(a_r >= 0.5, 1.0, 0.0)
    out = np.zeros((height, width, 4), dtype=np.float64)
    nz = a_r > 0
    out[:, :, :3][nz] = np.clip(rgb_r[nz] / a_r[nz, None], 0.0, 1.0)
    out[:, :, 3] = a_r
    return Image.fromarray(np.uint8(np.clip(out * 255.0 + 0.5, 0, 255)))


def tint_lume_edge(im):
    """Prime the lume's antialiased boundary with a midtone for the MIP pass."""
    arr = np.asarray(im.convert("RGBA")).astype(np.float32)
    lum = arr[:, :, :3] @ np.array([0.299, 0.587, 0.114], dtype=np.float32)
    edge = (arr[:, :, 3] > 128) & (lum > 110) & (lum < 165)
    arr[:, :, :3][edge] = np.array([170, 170, 85], dtype=np.float32)
    return Image.fromarray(np.uint8(np.clip(arr + 0.5, 0, 255)))


def tint_silhouette_edge(im):
    """Prime the outer hand edge with a darker midtone for the MIP pass."""
    arr = np.asarray(im.convert("RGBA")).astype(np.float32)
    opaque = arr[:, :, 3] > 128
    padded = np.pad(opaque, 1, mode="constant", constant_values=False)
    neighbours = np.zeros_like(opaque)
    for dy in (-1, 0, 1):
        for dx in (-1, 0, 1):
            if dy != 0 or dx != 0:
                neighbours |= padded[1 + dy:1 + dy + opaque.shape[0],
                                       1 + dx:1 + dx + opaque.shape[1]]
    edge = opaque & ~neighbours
    arr[:, :, :3][edge] = np.array([85, 85, 0], dtype=np.float32)
    return Image.fromarray(np.uint8(np.clip(arr + 0.5, 0, 255)))


def mip_monochrome(im, brighten_red=False):
    """Convert the MIP artwork to a single warm-ivory luminance ramp.

    The AMOLED artwork keeps its colour.  The 64-colour Solar MIP screens get
    one warm grayscale ramp instead, with a little lift so the pale dial ink
    stays the brightest element.  The second hand's former red tip is mapped
    to the top of the ramp so it remains immediately readable without hue.
    """
    arr = np.asarray(im.convert("RGBA")).astype(np.float32)
    rgb = arr[:, :, :3]
    lum = rgb[:, :, :3] @ np.array([0.2126, 0.7152, 0.0722], dtype=np.float32)
    lifted = np.clip(lum * 1.08 + 3.0, 0.0, 255.0)
    if brighten_red:
        redness = np.clip((rgb[:, :, 0] - rgb[:, :, 1]) / 80.0, 0.0, 1.0)
        lifted = lifted * (1.0 - redness) + 235.0 * redness
    arr[:, :, 0] = lifted
    arr[:, :, 1] = lifted * 0.975
    arr[:, :, 2] = lifted * 0.88
    return Image.fromarray(np.uint8(np.clip(arr + 0.5, 0, 255)))



def ring_mask(base_im):
    """Mask the warm 24-hour ring numerals (radius 230..330, R>G)."""
    arr = np.asarray(base_im.convert("RGB")).astype(np.int16)
    r = arr[:, :, 0]
    g = arr[:, :, 1]
    yy, xx = np.indices(arr.shape[:2])
    rr = np.sqrt((xx - 511.5) ** 2 + (yy - 511.5) ** 2)
    return (r > g + 4) & (g > 60) & (rr > 230) & (rr < 330)


def resize_mask(mask, width):
    im = Image.fromarray((mask * 255).astype("uint8"))
    im = im.resize((width, width), Image.Resampling.LANCZOS)
    return np.asarray(im) > 100


def dim_ring(face, mask):
    """Lower the ring's luminance on AMOLED so it reads as secondary."""
    arr = np.asarray(face.convert("RGB")).astype(np.float32)
    arr[mask] *= 0.55
    return Image.fromarray(np.uint8(np.clip(arr + 0.5, 0, 255)))


def dilate_mask(mask, size=5):
    im = Image.fromarray((mask * 255).astype("uint8"))
    return np.asarray(im.filter(ImageFilter.MaxFilter(size))) > 0


def erase_ring(face, mask):
    """Remove the ring numerals and fill with the same-radius dial texture."""
    arr = np.asarray(face.convert("RGB")).astype(np.float32)
    yy, xx = np.indices(arr.shape[:2])
    rad = np.sqrt((xx - 511.5) ** 2 + (yy - 511.5) ** 2)
    rb = np.round(rad).astype(np.int32)
    out = arr.copy()
    rng = np.random.default_rng(0x52494E47)
    for r in np.unique(rb[mask]):
        sel = mask & (rb == r)
        src = (~mask) & (np.abs(rb - r) <= 2)
        vals = arr[src]
        dark = vals[vals.max(axis=1) < 40]
        if len(dark) > 20:
            mean = dark.mean(axis=0)
            std = float(dark.std())
            noise = rng.normal(0.0, std, size=(int(sel.sum()), 1))
            out[sel] = np.clip(mean[None, :] + noise, 0, 255)
    return Image.fromarray(np.uint8(np.clip(out + 0.5, 0, 255)))

def mip_ring_mid(face, mask):
    """Map the ring to the mid-grey of the MIP monochrome ramp."""
    arr = np.asarray(face.convert("RGB")).astype(np.float32)
    arr[mask, 0] = 118.0
    arr[mask, 1] = 118.0 * 0.975
    arr[mask, 2] = 118.0 * 0.88
    return Image.fromarray(np.uint8(np.clip(arr + 0.5, 0, 255)))


OLD_SUBDIAL = (512.0, 714.0)
OLD_SUBDIAL_R = 118
NEW_SUBDIAL = (610.0, 855.0)


def inpaint(arr, mask, iterations=40):
    work = arr.copy()
    work[mask] = arr[~mask].mean(axis=0)
    for _ in range(iterations):
        avg = np.zeros_like(work)
        for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            avg += np.roll(work, (dy, dx), axis=(0, 1))
        avg *= 0.25
        work[mask] = avg[mask]
    return work


def move_subdial(view_base):
    """Erase the 6 o'clock sub-dial and re-place it where the hands cross
    least (just right of 6, between the 6 and 5 numerals).  The ring sprite
    is scaled down so it fits the clear patch without covering any artwork."""
    arr = np.asarray(view_base.convert("RGB")).astype(np.float32)
    lum = arr.max(axis=2)
    yy, xx = np.indices(lum.shape)
    dx = xx - OLD_SUBDIAL[0]
    dy = yy - OLD_SUBDIAL[1]
    dist = np.sqrt(dx * dx + dy * dy)
    old = (dist < OLD_SUBDIAL_R) & (lum > 35)
    ring_only = old & (dist > 92)

    # Sprite of the old ring (with its ticks) on transparent background.
    x0, y0 = 397, 599
    size = 230
    sprite = np.zeros((size, size, 4), dtype=np.float32)
    sprite[:, :, :3] = arr[y0:y0 + size, x0:x0 + size]
    sprite[:, :, 3] = ring_only[y0:y0 + size, x0:x0 + size] * 255.0
    sp = Image.fromarray(np.uint8(sprite)).resize((120, 120), Image.Resampling.LANCZOS)
    sp_arr = np.asarray(sp).astype(np.float32)

    # Erase the whole old sub-dial disc (ring, UTC label, battery icon) and
    # replace it with the level/noise of the surrounding dark dial texture.
    emask = dist < OLD_SUBDIAL_R
    filled = arr.copy()
    ann = (dist > 120) & (dist < 170) & (lum < 40)
    mean = arr[ann].mean(axis=0)
    std = float(arr[ann].std())
    rng = np.random.default_rng(0x52494E47)
    noise = rng.normal(0.0, std, size=(int(emask.sum()), 1))
    filled[emask] = np.clip(mean[None, :] + noise, 0, 255)

    # Paste the scaled ring at the new spot.
    nx = int(NEW_SUBDIAL[0]) - 60
    ny = int(NEW_SUBDIAL[1]) - 60
    a = (sp_arr[:, :, 3:4] / 255.0)
    region = filled[ny:ny + 120, nx:nx + 120]
    filled[ny:ny + 120, nx:nx + 120] = region * (1 - a) + sp_arr[:, :, :3] * a
    return Image.fromarray(np.uint8(np.clip(filled + 0.5, 0, 255)))

def write_drawables_xml(width, include_launcher):
    target = D.resource_dir(width) / "drawables"
    entries = []
    if include_launcher:
        entries.append('    <bitmap id="LauncherIcon" filename="launcher_icon.png" />')
    # drawBitmap2's affine transforms reject resource-compiler palette
    # bitmaps ("Source must not use a color palette"); packingFormat="png"
    # keeps these as true-colour bitmaps.
    entries += [
        '    <bitmap id="FaceBase" filename="face_base.png" packingFormat="png" />',
        '    <bitmap id="FaceBaseRingOff" filename="face_base_ring_off.png" packingFormat="png" />',
        '    <bitmap id="HourHand" filename="hour_hand.png" packingFormat="png" dithering="none" />',
        '    <bitmap id="MinuteHand" filename="minute_hand.png" packingFormat="png" dithering="none" />',
        '    <bitmap id="SecondHand" filename="second_hand.png" packingFormat="png" dithering="none" />',
    ]
    (target / "drawables.xml").write_text(XML_HEADER + "\n".join(entries) + "\n</drawables>\n")


def build_hands(width):
    target = D.resource_dir(width) / "drawables"
    dial_design = 2.0 * D.OUTER_BEZEL_CUT_RADIUS
    for spec in D.HANDS.values():
        im = Image.open(ART / spec["file"]).convert("RGBA")
        x0, y0, x1, y1 = spec["crop"]
        crop = im.crop((x0, y0, x1, y1))
        out_w = max(1, int(round((x1 - x0) * width / dial_design)))
        out_h = max(1, int(round((y1 - y0) * width / dial_design)))
        if out_w < 1 or out_h < 1:
            raise RuntimeError("empty hand crop for %s" % spec["file"])
        resized = resize_rgba(crop, out_w, out_h, width <= 280)
        if width <= 280:
            resized = tint_lume_edge(resized)
            resized = tint_silhouette_edge(resized)
            resized = mip_monochrome(resized, spec["id"] == "SecondHand")
        resized.save(target / (spec["file"].replace("_hand.webp", "_hand.png")), optimize=True)
        print("  %-6s %dx%d" % (spec["id"], out_w, out_h))


def main():
    BUILD.mkdir(exist_ok=True)
    base = clean_base()
    view_base = make_view_base(base)
    view_base = move_subdial(view_base)
    view_base.save(BUILD / "face_base_clean_1024.png", optimize=True)

    ring = ring_mask(view_base)
    for width in D.SCREEN_WIDTHS:
        target = D.resource_dir(width) / "drawables"
        target.mkdir(parents=True, exist_ok=True)
        face = view_base.resize((width, width), Image.Resampling.LANCZOS)
        if width <= 280:
            face = mip_monochrome(face)
        rmask = resize_mask(ring, width)
        dmask = dilate_mask(rmask)
        if width <= 280:
            dimmed = mip_ring_mid(face, rmask)
        else:
            dimmed = dim_ring(face, rmask)
        dimmed.save(target / "face_base.png", optimize=True)
        erase_ring(face, dmask).save(target / "face_base_ring_off.png", optimize=True)
        print("built %dpx face background" % width)
        build_hands(width)
        write_drawables_xml(width, width == D.DEFAULT_WIDTH)

    print("artwork resources ready")


if __name__ == "__main__":
    main()
