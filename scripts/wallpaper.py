#!/usr/bin/env python3
"""Draw a wallpaper from a palette: sky, moon or sun, stars, a Parthenon, a
Greek key band and some grain.

usage: wallpaper.py <palette.json> <out.png> [--width N] [--height N]
"""
import json
import math
import random
import sys
from PIL import Image, ImageDraw, ImageFilter, ImageChops


def hx(c, a=255):
    c = c.lstrip("#")
    return (int(c[0:2], 16), int(c[2:4], 16), int(c[4:6], 16), a)


def lerp(a, b, t):
    return tuple(int(a[i] + (b[i] - a[i]) * t) for i in range(3))


def vertical_gradient(w, h, top, bot, mid=None):
    img = Image.new("RGB", (1, h))
    px = img.load()
    for y in range(h):
        t = y / max(1, h - 1)
        if mid is not None and t < 0.5:
            c = lerp(top, mid, t / 0.5)
        elif mid is not None:
            c = lerp(mid, bot, (t - 0.5) / 0.5)
        else:
            c = lerp(top, bot, t)
        px[0, y] = c
    return img.resize((w, h), Image.BILINEAR)


def radial(w, h, cx, cy, radius, color, peak=120):
    """Soft glow. Drawn small and scaled up, it's faster."""
    sw, sh = 96, 54
    small = Image.new("L", (sw, sh), 0)
    p = small.load()
    for y in range(sh):
        for x in range(sw):
            dx = (x / sw - cx / w) * w
            dy = (y / sh - cy / h) * h
            d = math.hypot(dx, dy) / radius
            v = max(0.0, 1.0 - d)
            p[x, y] = int(peak * (v ** 2.2))
    small = small.resize((w, h), Image.BICUBIC)
    layer = Image.new("RGBA", (w, h), color)
    layer.putalpha(small)
    return layer


def meander(d, x, y, w, h, color, t=3, u=34):
    n = max(1, int(w // u))
    for i in range(n):
        x0 = x + i * u
        pts = [(x0, y + h - t), (x0, y), (x0 + u * 0.72, y),
               (x0 + u * 0.72, y + h * 0.55), (x0 + u * 0.30, y + h * 0.55),
               (x0 + u * 0.30, y + h * 0.22), (x0 + u * 0.55, y + h * 0.22)]
        d.line(pts, fill=color, width=t, joint="curve")


def temple(w, h, color, base_y, fluted=None, col_count=8):
    """Parthenon silhouette drawn onto an RGBA layer."""
    layer = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)

    span = int(w * 0.44)
    col_w = int(span / col_count * 0.54)
    gap = (span - col_w * col_count) / max(1, col_count - 1)
    left = w // 2 - span // 2
    col_h = int(h * 0.20)
    step_h = 14

    # stylobate (three steps)
    for i in range(3):
        inset = i * 16
        d.rectangle([left - 46 + inset, base_y - i * step_h,
                     left + span + 46 - inset, base_y - (i - 1) * step_h - 1], fill=color)

    # columns
    for i in range(col_count):
        x = left + i * (col_w + gap)
        d.rectangle([x, base_y - 3 * step_h - col_h, x + col_w, base_y - 3 * step_h], fill=color)
        # capital + base flare
        d.rectangle([x - 5, base_y - 3 * step_h - col_h - 9,
                     x + col_w + 5, base_y - 3 * step_h - col_h], fill=color)
        d.rectangle([x - 4, base_y - 3 * step_h - 2, x + col_w + 4, base_y - 3 * step_h], fill=color)
        if fluted is not None:
            for k in (0.30, 0.52, 0.74):
                fx = int(x + col_w * k)
                d.line([(fx, base_y - 3 * step_h - col_h + 8),
                        (fx, base_y - 3 * step_h - 4)], fill=fluted, width=1)

    # entablature
    ent_y = base_y - 3 * step_h - col_h - 9
    d.rectangle([left - 26, ent_y - 26, left + span + 26, ent_y], fill=color)
    d.rectangle([left - 36, ent_y - 34, left + span + 36, ent_y - 26], fill=color)

    # pediment
    d.polygon([(left - 48, ent_y - 34),
               (w // 2, ent_y - 34 - int(h * 0.075)),
               (left + span + 48, ent_y - 34)], fill=color)
    return layer


def build(pal, w=1920, h=1080, seed=None, mood="classic"):
    dark = pal.get("mode", "dark") == "dark"
    c = pal["colors"]
    random.seed(seed if seed is not None else hash(pal["id"]) & 0xFFFF)

    top = hx(c["bg0"])
    bot = hx(c["bg2"]) if dark else hx("#E9DFCC")
    mid = hx(c["bg1"]) if dark else hx("#F6F1E7")
    img = vertical_gradient(w, h, top[:3], bot[:3], mid[:3]).convert("RGBA")

    horizon = int(h * 0.80)

    # celestial disc: faint radial fill + thin ring, soft outer glow
    moods = {
        "classic":  (0.185, 0.775, 0.255, 320, 3.4),
        "eclipse":  (0.135, 0.700, 0.215, 120, 2.6),
        "twilight": (0.225, 0.230, 0.360, 380, 4.0),
        "horizon":  (0.215, 0.840, 0.360, 260, 3.8),
    }
    dr, dcx, dcy, nstars, glowmul = moods.get(mood, moods["classic"])
    disc_r = int(h * dr)
    disc_cx = int(w * dcx)
    disc_cy = int(h * dcy)
    glow_col = hx(c["gold"], 255)
    img.alpha_composite(radial(w, h, disc_cx, disc_cy, disc_r * glowmul, glow_col, peak=46 if dark else 26))

    disc_col = hx(c["gold"], 255) if dark else hx("#FDF8EC", 255)
    disc = radial(w, h, disc_cx, disc_cy, disc_r, disc_col, peak=34 if dark else 120)
    mask = Image.new("L", (w, h), 0)
    ImageDraw.Draw(mask).ellipse([disc_cx - disc_r, disc_cy - disc_r,
                                  disc_cx + disc_r, disc_cy + disc_r], fill=255)
    disc.putalpha(ImageChops.multiply(disc.getchannel("A"), mask))
    img.alpha_composite(disc)

    ring = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    rd = ImageDraw.Draw(ring)
    rd.ellipse([disc_cx - disc_r, disc_cy - disc_r, disc_cx + disc_r, disc_cy + disc_r],
               outline=hx(c["gold"], 125 if dark else 165), width=2)
    img.alpha_composite(ring)

    # stars
    if dark:
        stars = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        sd = ImageDraw.Draw(stars)
        for _ in range(nstars):
            x = random.randint(0, w)
            y = random.randint(0, int(h * 0.66))
            r = random.choice([1, 1, 1, 2])
            a = random.randint(14, 90)
            sd.ellipse([x, y, x + r, y + r], fill=hx(c["fg"], a))
        img.alpha_composite(stars)

    # temple
    shade = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    sd0 = ImageDraw.Draw(shade)
    sd0.ellipse([w * 0.5 - w * 0.27, horizon + 2, w * 0.5 + w * 0.27, horizon + 46],
                fill=hx(c["shadow"], 90 if dark else 40))
    img.alpha_composite(shade.filter(ImageFilter.GaussianBlur(18)))

    tcol = hx(c["fg"], 26) if dark else hx("#6E5B41", 46)
    flutes = hx(c["bg0"], 90) if dark else hx("#F4EFE5", 120)
    img.alpha_composite(temple(w, h, tcol, horizon, flutes))

    # horizon line
    line = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    ld = ImageDraw.Draw(line)
    ld.line([(0, horizon + 1), (w, horizon + 1)], fill=hx(c["gold"], 60 if dark else 80), width=1)
    img.alpha_composite(line)

    # greek key band (delicate, fading at both ends)
    band = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    bd = ImageDraw.Draw(band)
    meander(bd, -6, h - 52, w + 12, 20, hx(c["gold"], 42 if dark else 70), t=2, u=26)
    bd.line([(0, h - 34), (w, h - 34)], fill=hx(c["gold"], 40 if dark else 66), width=1)
    fade = Image.new("L", (w, h), 0)
    fp = fade.load()
    for x in range(w):
        t = min(x, w - x) / (w * 0.5)
        v = int(255 * min(1.0, t * 1.6))
        for y in range(h - 80, h):
            fp[x, y] = v
    band.putalpha(ImageChops.multiply(band.getchannel("A"), fade))
    img.alpha_composite(band)

    # soft vignette (dark at the edges)
    sw, sh = 96, 54
    vg = Image.new("L", (sw, sh), 0)
    vp = vg.load()
    for y in range(sh):
        for x in range(sw):
            dx = (x / sw - 0.5) * 2
            dy = (y / sh - 0.5) * 2
            d = min(1.0, math.hypot(dx, dy) / 1.45)
            vp[x, y] = int((d ** 2.4) * (70 if dark else 30))
    vg = vg.resize((w, h), Image.BICUBIC)
    vlay = Image.new("RGBA", (w, h), hx(c["shadow"], 255))
    vlay.putalpha(vg)
    img.alpha_composite(vlay)

    # grain
    gw, gh = w // 3, h // 3
    noise = Image.effect_noise((gw, gh), 14).convert("L").resize((w, h), Image.BILINEAR)
    grain = Image.new("RGBA", (w, h), (255, 255, 255, 0))
    grain.putalpha(noise.point(lambda v: int(abs(v - 128) * 0.22)))
    img.alpha_composite(grain)

    return img.convert("RGB")


if __name__ == "__main__":
    pal_path, out = sys.argv[1], sys.argv[2]
    w = 1920
    h = 1080
    args = sys.argv[3:]
    if "--width" in args:
        w = int(args[args.index("--width") + 1])
    if "--height" in args:
        h = int(args[args.index("--height") + 1])
    mood = "classic"
    if "--mood" in args:
        mood = args[args.index("--mood") + 1]
    seed = None
    if "--seed" in args:
        seed = int(args[args.index("--seed") + 1])
    pal = json.load(open(pal_path))
    build(pal, w, h, seed=seed, mood=mood).save(out, optimize=True)
    print(f"wrote {out} ({w}x{h})")
