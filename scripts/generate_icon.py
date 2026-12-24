#!/usr/bin/env python3
"""Produce the Kali Linux Mobile app icon asset from the approved master.

Usage:
    python3 scripts/generate_icon.py
    python3 scripts/generate_icon.py --source path/to/master.png --output path/to/AppIcon.png

The canonical 1024x1024 artwork lives in scripts/icon_master.png (indigo aurora
with orbital rings, a bold white "K", and the orange terminal prompt badge).
This script validates the master, flattens it to opaque RGB, and writes an
optimized PNG to the asset catalog. Keeping the master and generator in the
repository makes icon regeneration deterministic and avoids the asset drifting
from its documented source.
"""

from __future__ import annotations

import argparse
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
DEFAULT_SOURCE = ROOT / "scripts" / "icon_master.png"
DEFAULT_OUTPUT = ROOT / "KaliMobile" / "Assets.xcassets" / "AppIcon.appiconset" / "AppIcon.png"
ICON_SIZE = (1024, 1024)


def main() -> int:
    parser = argparse.ArgumentParser(description="Generate the Kali Linux Mobile app icon")
    parser.add_argument("--source", type=Path, default=DEFAULT_SOURCE, help="master artwork PNG")
    parser.add_argument("--output", type=Path, default=DEFAULT_OUTPUT, help="asset output path")
    args = parser.parse_args()

    if not args.source.is_file():
        raise SystemExit(f"error: icon master not found at {args.source}")

    with Image.open(args.source) as source:
        source.load()
        if source.size != ICON_SIZE:
            raise SystemExit(
                f"error: icon master must be {ICON_SIZE[0]}x{ICON_SIZE[1]} "
                f"(got {source.size[0]}x{source.size[1]})"
            )
        # The App Store rejects icons with an alpha channel, so flatten onto a
        # solid dark background if the master has transparency.
        if source.mode in ("RGBA", "LA") or "transparency" in source.info:
            rgba = source.convert("RGBA")
            flattened = Image.new("RGB", ICON_SIZE, (10, 9, 27))
            flattened.paste(rgba, mask=rgba.getchannel("A"))
            icon = flattened
        else:
            icon = source.convert("RGB")

    args.output.parent.mkdir(parents=True, exist_ok=True)
    icon.save(args.output, format="PNG", optimize=True)
    print(f"Wrote {args.output} ({args.output.stat().st_size:,} bytes) from {args.source}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
