#!/usr/bin/env python3
"""Build opaque Play Store icon + feature graphic for K-Pax."""
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
SRC = ROOT / "assets" / "brand" / "logo.png"
OUT = ROOT / "build" / "play-listing"
OUT.mkdir(parents=True, exist_ok=True)

BG = (16, 20, 28)  # Nord-ish dark, solid RGB (no alpha)


def main() -> None:
    src = Image.open(SRC).convert("RGBA")
    print("source", SRC, src.size, "mode was converted to RGBA")

    icon = Image.new("RGB", (512, 512), BG)
    scaled = src.resize((512, 512), Image.Resampling.LANCZOS)
    icon.paste(scaled, (0, 0), scaled)
    icon_path = OUT / "kpax-play-icon-512.png"
    icon.save(icon_path, "PNG", optimize=True)
    check = Image.open(icon_path)
    print(
        "icon",
        icon_path,
        check.size,
        check.mode,
        "corner",
        check.getpixel((10, 10)),
        "center",
        check.getpixel((256, 256)),
    )

    feature = Image.new("RGB", (1024, 500), BG)
    mark = src.resize((320, 320), Image.Resampling.LANCZOS)
    feature.paste(mark, ((1024 - 320) // 2, (500 - 320) // 2), mark)
    feature_path = OUT / "kpax-feature-1024x500.png"
    feature.save(feature_path, "PNG", optimize=True)
    print("feature", feature_path, feature.size)


if __name__ == "__main__":
    main()
