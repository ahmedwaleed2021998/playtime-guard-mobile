#!/usr/bin/env python3
"""Generate the Playtime Guard launcher icon (warm terracotta -> amber clock).

Requires Pillow. Outputs PNGs to assets/icon/.
"""
from __future__ import annotations

import pathlib

from PIL import Image, ImageDraw, ImageFilter

OUT = pathlib.Path(__file__).resolve().parent.parent / "assets" / "icon"
SIZES = {
    "mdpi": 48,
    "hdpi": 72,
    "xhdpi": 96,
    "xxhdpi": 144,
    "xxxhdpi": 192,
}
BASE = 1024
SS = 2  # supersampling factor for smooth edges


def lerp(a: int, b: int, t: float) -> int:
    return int(round(a + (b - a) * t))


def rounded_mask(size: int, radius: int) -> Image.Image:
    mask = Image.new("L", (size, size), 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, size - 1, size - 1), radius=radius, fill=255)
    return mask


def build_master() -> Image.Image:
    n = BASE * SS
    # Diagonal warm gradient: deep terracotta -> sunset orange -> amber.
    stops = [
        (0.00, (0xC2, 0x3A, 0x0C)),
        (0.45, (0xD9, 0x4A, 0x12)),
        (0.78, (0xF2, 0x7A, 0x0E)),
        (1.00, (0xFB, 0xA8, 0x1C)),
    ]
    grad = Image.new("RGB", (n, n))
    px = grad.load()
    for y in range(n):
        for x in range(n):
            t = (x / (n - 1) * 0.42 + y / (n - 1) * 0.58)
            for i in range(len(stops) - 1):
                t0, c0 = stops[i]
                t1, c1 = stops[i + 1]
                if t <= t1:
                    f = (t - t0) / (t1 - t0)
                    px[x, y] = (lerp(c0[0], c1[0], f), lerp(c0[1], c1[1], f), lerp(c0[2], c1[2], f))
                    break
            else:
                px[x, y] = stops[-1][1]

    img = grad.convert("RGBA")

    # Soft glow in the upper-left corner for depth.
    glow = Image.new("RGBA", (n, n), (0, 0, 0, 0))
    gd = ImageDraw.Draw(glow)
    gd.ellipse((-n * 0.25, -n * 0.35, n * 0.75, n * 0.55), fill=(255, 224, 170, 70))
    glow = glow.filter(ImageFilter.GaussianBlur(n * 0.09))
    img = Image.alpha_composite(img, glow)

    d = ImageDraw.Draw(img)
    cx, cy = n * 0.5, n * 0.5
    ring_r = n * 0.30
    ring_w = n * 0.062
    cream = (0xFF, 0xF7, 0xED, 255)
    cream_soft = (0xFF, 0xEC, 0xD5, 130)

    # Subtle inner disc to give the clock face body.
    d.ellipse((cx - ring_r, cy - ring_r, cx + ring_r, cy + ring_r), fill=(0x7A, 0x1F, 0x08, 58))

    # Clock ring.
    d.ellipse(
        (cx - ring_r, cy - ring_r, cx + ring_r, cy + ring_r),
        outline=cream,
        width=int(ring_w),
    )

    # Hour ticks (12, 3, 6, 9).
    tick_start = ring_r - ring_w * 0.5 - n * 0.070
    tick_end = ring_r - ring_w * 0.5 - n * 0.022
    for k in range(12):
        import math

        ang = math.radians(k * 30 - 90)
        major = k % 3 == 0
        s = tick_start if major else tick_end - (tick_end - tick_start) * 0.45
        e = tick_end
        w = n * (0.020 if major else 0.011)
        col = cream if major else cream_soft
        d.line(
            (cx + s * math.cos(ang), cy + s * math.sin(ang), cx + e * math.cos(ang), cy + e * math.sin(ang)),
            fill=col,
            width=int(w),
        )

    # Hands at "10:10" with round caps.
    def hand(angle_deg: float, length: float, width: float, color) -> None:
        import math

        ang = math.radians(angle_deg - 90)
        ex, ey = cx + length * math.cos(ang), cy + length * math.sin(ang)
        w = int(width)
        d.line((cx, cy, ex, ey), fill=color, width=w)
        r = w / 2
        d.ellipse((ex - r, ey - r, ex + r, ey + r), fill=color)
        d.ellipse((cx - r, cy - r, cx + r, cy + r), fill=color)

    hand(305, ring_r * 0.56, n * 0.058, cream)  # hour hand -> ~10 o'clock
    hand(60, ring_r * 0.76, n * 0.044, cream)  # minute hand -> 2 o'clock
    d.ellipse((cx - n * 0.052, cy - n * 0.052, cx + n * 0.052, cy + n * 0.052), fill=(0xFF, 0xD5, 0x4F, 255))
    d.ellipse((cx - n * 0.022, cy - n * 0.022, cx + n * 0.022, cy + n * 0.022), fill=(0xB2, 0x3A, 0x0C, 255))

    # Small amber "spark" dots echoing the pause/play idea.
    for dx, dy, r in ((0.705, 0.255, 0.024), (0.245, 0.735, 0.016)):
        d.ellipse((n * dx - n * r, n * dy - n * r, n * dx + n * r, n * dy + n * r), fill=(0xFF, 0xE0, 0x82, 255))

    # Apply rounded-square alpha mask (Android will also mask on newer versions).
    mask = rounded_mask(n, int(n * 0.225))
    img.putalpha(mask)
    return img.resize((BASE, BASE), Image.LANCZOS)


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    master = build_master()
    master.save(OUT / "ic_launcher-1024.png")
    for density, size in SIZES.items():
        master.resize((size, size), Image.LANCZOS).save(OUT / f"ic_launcher-{density}.png")
    print("Icons written to", OUT)


if __name__ == "__main__":
    main()
