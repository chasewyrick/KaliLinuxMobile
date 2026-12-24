#!/usr/bin/env python3
"""Generate the Kali Linux Mobile app icon (1024x1024) with Pillow.

Usage:
    python3 scripts/generate_icon.py

The icon is an original mark: a glowing terminal prompt (">_") inside a
honeycomb-style hexagon on a deep blue-black background.
"""

from __future__ import annotations

import math
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parent.parent
OUTPUT = ROOT / "KaliMobile" / "Assets.xcassets" / "AppIcon.appiconset" / "AppIcon.png"
SIZE = 1024


def lerp(a: tuple[int, int, int], b: tuple[int, int, int], t: float) -> tuple[int, int, int]:
    return tuple(int(round(a[i] + (b[i] - a[i]) * t)) for i in range(3))  # type: ignore[return-value]


def vertical_gradient(top: tuple[int, int, int], bottom: tuple[int, int, int]) -> Image.Image:
    image = Image.new("RGB", (SIZE, SIZE), top)
    draw = ImageDraw.Draw(image)
    for y in range(SIZE):
        t = y / (SIZE - 1)
        # Ease the transition so most of the canvas stays deep and dark.
        eased = t ** 0.8
        draw.line([(0, y), (SIZE, y)], fill=lerp(top, bottom, eased))
    return image


def radial_glow(center: tuple[float, float], radius: float, color: tuple[int, int, int], max_alpha: int) -> Image.Image:
    layer = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    pixels = layer.load()
    cx, cy = center
    for y in range(SIZE):
        for x in range(SIZE):
            distance = math.hypot(x - cx, y - cy)
            if distance >= radius:
                continue
            falloff = 1.0 - distance / radius
            alpha = int(max_alpha * (falloff ** 2.2))
            if alpha > 0:
                pixels[x, y] = (color[0], color[1], color[2], alpha)
    return layer


def hexagon_points(center: tuple[float, float], radius: float) -> list[tuple[float, float]]:
    cx, cy = center
    return [
        (cx + radius * math.cos(math.radians(-90 + 60 * i)), cy + radius * math.sin(math.radians(-90 + 60 * i)))
        for i in range(6)
    ]


def main() -> int:
    top = (12, 35, 64)
    bottom = (3, 6, 11)
    base = vertical_gradient(top, bottom).convert("RGBA")

    # Ambient blue glow behind the mark.
    glow = radial_glow((512, 470), 620, (43, 140, 255), 110)
    base = Image.alpha_composite(base, glow)

    # Soft corner darkening (kept subtle so the full-bleed icon looks seamless
    # under the iOS rounded-rectangle mask).
    corners = Image.new("L", (SIZE, SIZE), 0)
    corner_pixels = corners.load()
    for y in range(SIZE):
        for x in range(SIZE):
            dx = (x - SIZE / 2) / (SIZE / 2)
            dy = (y - SIZE / 2) / (SIZE / 2)
            distance = math.sqrt(dx * dx + dy * dy)
            t = max(0.0, min(1.0, (distance - 0.62) / 0.78))
            corner_pixels[x, y] = int(110 * (t ** 1.7))
    dark = Image.new("RGBA", (SIZE, SIZE), (1, 4, 9, 255))
    dark.putalpha(corners)
    base = Image.alpha_composite(base, dark)

    center = (512.0, 505.0)
    outer = hexagon_points(center, 392)
    inner = hexagon_points(center, 354)
    tint = (43, 166, 255)
    cyan = (92, 225, 230)

    # --- Faint circuit spokes behind the hexagon -------------------------
    spokes = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    sdraw = ImageDraw.Draw(spokes)
    for index, point in enumerate(outer):
        dx = point[0] - center[0]
        dy = point[1] - center[1]
        length = math.hypot(dx, dy)
        ux, uy = dx / length, dy / length
        start = (center[0] + ux * 430, center[1] + uy * 430)
        end = (center[0] + ux * (610 if index % 2 == 0 else 520), center[1] + uy * (610 if index % 2 == 0 else 520))
        sdraw.line([start, end], fill=(43, 166, 255, 58), width=6)
        r = 11 if index % 2 == 0 else 8
        sdraw.ellipse([end[0] - r, end[1] - r, end[0] + r, end[1] + r], fill=(92, 225, 230, 115))
    spokes = spokes.filter(ImageFilter.GaussianBlur(0.8))
    base = Image.alpha_composite(base, spokes)

    # --- Hexagon outer glow ----------------------------------------------
    hex_glow = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    hdraw = ImageDraw.Draw(hex_glow)
    hdraw.polygon(outer, outline=(30, 130, 255, 235), width=30)
    hex_glow = hex_glow.filter(ImageFilter.GaussianBlur(34))
    base = Image.alpha_composite(base, hex_glow)

    hex_soft = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    hsdraw = ImageDraw.Draw(hex_soft)
    hsdraw.polygon(outer, outline=(80, 200, 255, 220), width=10)
    hex_soft = hex_soft.filter(ImageFilter.GaussianBlur(5))
    base = Image.alpha_composite(base, hex_soft)

    # --- Hexagon body fill + crisp strokes -------------------------------
    body = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    bdraw = ImageDraw.Draw(body)
    bdraw.polygon(outer, fill=(5, 12, 23, 190))
    base = Image.alpha_composite(base, body)

    stroke = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    st_draw = ImageDraw.Draw(stroke)
    st_draw.line(outer + [outer[0]], fill=(120, 220, 255, 255), width=13, joint="curve")
    base = Image.alpha_composite(base, stroke)

    inner_layer = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    idraw = ImageDraw.Draw(inner_layer)
    idraw.line(inner + [inner[0]], fill=(43, 166, 255, 135), width=3, joint="curve")
    base = Image.alpha_composite(base, inner_layer)

    # Vertex nodes.
    nodes = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    ndraw = ImageDraw.Draw(nodes)
    for index, point in enumerate(outer):
        r = 15 if index in (0, 2, 4) else 11
        color = (92, 225, 230, 255) if index in (0, 2, 4) else (43, 166, 255, 255)
        ndraw.ellipse([point[0] - r, point[1] - r, point[0] + r, point[1] + r], fill=(5, 12, 23, 255))
        ndraw.ellipse([point[0] - r + 6, point[1] - r + 6, point[0] + r - 6, point[1] + r - 6], fill=color)
    nodes_glow = nodes.filter(ImageFilter.GaussianBlur(10))
    base = Image.alpha_composite(base, nodes_glow)
    base = Image.alpha_composite(base, nodes)

    # --- Terminal prompt ">_" ---------------------------------------------
    # Caret: two thick strokes with rounded ends.
    caret_layer = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    cdraw = ImageDraw.Draw(caret_layer)
    stroke_width = 64
    top_left = (376, 370)
    elbow = (548, 505)
    bottom_left = (376, 640)

    def thick_segment(draw: ImageDraw.ImageDraw, a: tuple[int, int], b: tuple[int, int], fill, width: int) -> None:
        draw.line([a, b], fill=fill, width=width)
        r = width / 2
        for point in (a, b):
            draw.ellipse([point[0] - r, point[1] - r, point[0] + r, point[1] + r], fill=fill)

    thick_segment(cdraw, top_left, elbow, (240, 248, 255, 255), stroke_width)
    thick_segment(cdraw, elbow, bottom_left, (240, 248, 255, 255), stroke_width)

    # Cursor / underscore block to the right of the caret.
    block = [588, 602, 742, 666]
    cdraw.rounded_rectangle(block, radius=30, fill=(92, 225, 230, 255))

    # Glow behind the prompt.
    prompt_glow = caret_layer.filter(ImageFilter.GaussianBlur(28))
    # Tint the glow cyan-blue while keeping the prompt shape.
    r, g, b, a = prompt_glow.split()
    tinted = Image.merge(
        "RGBA",
        (
            r.point(lambda value: min(255, int(value * 0.35))),
            g.point(lambda value: min(255, int(value * 0.85))),
            b.point(lambda value: min(255, int(value * 1.15))),
            a.point(lambda value: min(255, int(value * 0.95))),
        ),
    )
    base = Image.alpha_composite(base, tinted)

    # Soft drop shadow under the prompt for depth.
    shadow = caret_layer.filter(ImageFilter.GaussianBlur(10))
    shadow_alpha = shadow.split()[3].point(lambda value: int(value * 0.55))
    shadow_layer = Image.merge("RGBA", (Image.new("L", (SIZE, SIZE), 0), Image.new("L", (SIZE, SIZE), 6), Image.new("L", (SIZE, SIZE), 14), shadow_alpha))
    shadow_layer = Image.eval(shadow_layer, lambda value: value)
    # Offset the shadow slightly downward.
    offset_shadow = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    offset_shadow.paste(shadow_layer, (0, 10))
    base = Image.alpha_composite(base, offset_shadow)
    base = Image.alpha_composite(base, caret_layer)

    # Thin horizontal accent line under the prompt.
    accents = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    adraw = ImageDraw.Draw(accents)
    adraw.rounded_rectangle([382, 716, 642, 722], radius=3, fill=(43, 166, 255, 150))
    adraw.rounded_rectangle([382, 732, 512, 736], radius=2, fill=(92, 225, 230, 90))
    base = Image.alpha_composite(base, accents)

    # Final subtle bottom-light gradient to add polish.
    sheen = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    sheen_draw = ImageDraw.Draw(sheen)
    for y in range(760, SIZE):
        t = (y - 760) / (SIZE - 760)
        sheen_draw.line([(0, y), (SIZE, y)], fill=(0, 0, 0, int(80 * t)))
    base = Image.alpha_composite(base, sheen)

    # Flatten to opaque RGB for the App Store icon.
    final = Image.new("RGB", (SIZE, SIZE), (5, 7, 11))
    final.paste(base, (0, 0), base)
    OUTPUT.parent.mkdir(parents=True, exist_ok=True)
    final.save(OUTPUT, format="PNG", optimize=True)
    print(f"Wrote {OUTPUT} ({OUTPUT.stat().st_size:,} bytes)")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
