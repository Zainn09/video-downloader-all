"""Generate Trioload launcher icons, splash art and in-app logo from code.

Run from the repository root:
    python tools/make_icons.py

The mark is intentionally geometric: a chain link opening into a download
arrow, rendered in emerald on deep charcoal.
"""

from __future__ import annotations

import math
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter, ImageOps

ROOT = Path(__file__).resolve().parent.parent
MOBILE = ROOT / "mobile"
ASSETS = MOBILE / "assets" / "icon"
RES = MOBILE / "android" / "app" / "src" / "main" / "res"

SS = 4  # supersampling factor
SIZE = 1024
W = SIZE * SS


def vertical_gradient(size: int, top: str, bottom: str) -> Image.Image:
    mask = Image.linear_gradient("L").resize((size, size), Image.Resampling.BICUBIC)
    return ImageOps.colorize(mask, black=top, white=bottom).convert("RGBA")


def radial_alpha(size: int, cx: float, cy: float, radius: float, peak: int) -> Image.Image:
    """A soft round alpha mask with its brightest point at (cx, cy)."""
    scale = 4
    small = size // scale
    img = Image.new("L", (small, small), 0)
    # Build a coarse radial field, then blur and upscale for a smooth falloff.
    px = img.load()
    for y in range(small):
        for x in range(small):
            distance = math.hypot((x - cx * small), (y - cy * small))
            value = max(0.0, 1.0 - distance / (radius * small))
            px[x, y] = int((value ** 2) * peak)
    img = img.filter(ImageFilter.GaussianBlur(small * 0.04))
    return img.resize((size, size), Image.Resampling.BICUBIC)


def mark_mask(size: int) -> Image.Image:
    """Transparent mask for the link + download arrow mark."""
    m = Image.new("L", (size, size), 0)
    d = ImageDraw.Draw(m)
    s = size / 1024.0

    def box(*values: float):
        return [v * s for v in values]

    # Chain link: a thick ring with a deliberate opening at the bottom where
    # the download stem passes through.
    cx, cy = 512, 336
    outer, inner = 146, 82
    d.ellipse(box(cx - outer, cy - outer, cx + outer, cy + outer), fill=255)
    d.ellipse(box(cx - inner, cy - inner, cx + inner, cy + inner), fill=0)
    # Open the link at the bottom.
    d.rectangle(box(cx - 56, cy + 76, cx + 56, cy + 170), fill=0)

    # Download stem, rounded.
    d.rounded_rectangle(box(cx - 52, cy + 36, cx + 52, 664), radius=52 * s, fill=255)
    # Arrow head as two thick rounded strokes meeting at the tip.
    stroke = int(106 * s)
    d.line(box(352, 604, 512, 782), fill=255, width=stroke, joint="curve")
    d.line(box(672, 604, 512, 782), fill=255, width=stroke, joint="curve")
    # Round the arrow tip and wing ends.
    for x, y, r in ((352, 604, 53), (672, 604, 53), (512, 782, 53)):
        d.ellipse(box(x - r, y - r, x + r, y + r), fill=255)

    # A small tray under the arrow completes the download metaphor.
    d.rounded_rectangle(box(300, 842, 724, 908), radius=33 * s, fill=255)
    return m


def mark_image(size: int, *, glow: bool = True) -> Image.Image:
    mask = mark_mask(size)
    gradient = vertical_gradient(size, "#7CF5AE", "#10A56F")
    mark = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    mark.paste(gradient, (0, 0), mask)

    # Inner highlight along the top of the mark.
    highlight = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    d = ImageDraw.Draw(highlight)
    s = size / 1024.0
    d.arc(
        [346 * s, 200 * s, 678 * s, 476 * s],
        start=200,
        end=330,
        fill=(210, 255, 228, 150),
        width=int(12 * s),
    )
    highlight.putalpha(Image.composite(highlight.getchannel("A"), Image.new("L", (size, size), 0), mask))
    mark = Image.alpha_composite(mark, highlight.filter(ImageFilter.GaussianBlur(2 * s)))

    if glow:
        halo = Image.new("RGBA", (size, size), (0, 0, 0, 0))
        halo.paste((74, 222, 128, 140), (0, 0), mask)
        halo = halo.filter(ImageFilter.GaussianBlur(34 * s))
        result = Image.new("RGBA", (size, size), (0, 0, 0, 0))
        result = Image.alpha_composite(result, halo)
        result = Image.alpha_composite(result, mark)
        return result
    return mark


def app_icon(size: int = SIZE) -> Image.Image:
    canvas = size * SS
    mask = Image.new("L", (canvas, canvas), 0)
    ImageDraw.Draw(mask).rounded_rectangle(
        [0, 0, canvas - 1, canvas - 1], radius=int(232 * canvas / 1024), fill=255
    )

    base = vertical_gradient(canvas, "#161F1B", "#090C0B")
    icon = Image.new("RGBA", (canvas, canvas), (0, 0, 0, 0))
    icon.paste(base, (0, 0), mask)

    # Emerald atmosphere.
    glow = Image.new("RGBA", (canvas, canvas), (0, 0, 0, 0))
    glow.paste((30, 140, 92, 255), (0, 0), radial_alpha(canvas, 0.32, 0.12, 0.9, 150))
    icon = Image.alpha_composite(icon, glow)

    # Soft diagonal sheen.
    sheen = Image.new("RGBA", (canvas, canvas), (0, 0, 0, 0))
    sd = ImageDraw.Draw(sheen)
    sd.polygon(
        [
            (0, int(canvas * 0.55)),
            (canvas, int(canvas * 0.08)),
            (canvas, int(canvas * 0.22)),
            (0, int(canvas * 0.72)),
        ],
        fill=(255, 255, 255, 10),
    )
    icon = Image.alpha_composite(icon, sheen)

    # Fine inner rim.
    rim = Image.new("RGBA", (canvas, canvas), (0, 0, 0, 0))
    ImageDraw.Draw(rim).rounded_rectangle(
        [int(3 * canvas / 1024), int(3 * canvas / 1024), canvas - int(3 * canvas / 1024), canvas - int(3 * canvas / 1024)],
        radius=int(230 * canvas / 1024),
        outline=(120, 220, 170, 40),
        width=max(2, int(2 * canvas / 1024)),
    )
    icon = Image.alpha_composite(icon, rim)

    # Mark occupies a confident but not crowded portion of the tile.
    mark_scale = 0.94
    mark_size = int(canvas * mark_scale)
    mark = mark_image(mark_size)
    offset = (canvas - mark_size) // 2
    icon.alpha_composite(mark, (offset, int(offset * 0.94)))

    icon = icon.resize((size, size), Image.Resampling.LANCZOS)
    # Preserve rounded transparency.
    rounded = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    rounded.paste(icon, (0, 0), mask.resize((size, size), Image.Resampling.LANCZOS))
    return rounded


def save_png(image: Image.Image, path: Path) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    image.save(path, "PNG", optimize=True)


def main() -> None:
    ASSETS.mkdir(parents=True, exist_ok=True)

    master = app_icon(1024)
    save_png(master, ASSETS / "app_icon.png")

    # Transparent mark for adaptive icons and in-app accents.
    save_png(mark_image(1024, glow=False), ASSETS / "logo_mark.png")

    # Splash art: mark on the charcoal tile.
    save_png(master, MOBILE / "android" / "app" / "src" / "main" / "res" / "drawable" / "splash_logo.png")

    legacy_sizes = {"mdpi": 48, "hdpi": 72, "xhdpi": 96, "xxhdpi": 144, "xxxhdpi": 192}
    for density, px in legacy_sizes.items():
        resized = master.resize((px, px), Image.Resampling.LANCZOS)
        save_png(resized, RES / f"mipmap-{density}" / "ic_launcher.png")
        save_png(resized, RES / f"mipmap-{density}" / "ic_launcher_round.png")

    # Adaptive foreground: 108dp canvas with the mark inside the 66dp safe zone.
    foreground_sizes = {"mdpi": 108, "hdpi": 162, "xhdpi": 216, "xxhdpi": 324, "xxxhdpi": 432}
    for density, px in foreground_sizes.items():
        fg = Image.new("RGBA", (px, px), (0, 0, 0, 0))
        mark_px = int(px * 0.80)
        mark = mark_image(mark_px, glow=True)
        fg.alpha_composite(mark, ((px - mark_px) // 2, (px - mark_px) // 2))
        save_png(fg, RES / f"mipmap-{density}" / "ic_launcher_foreground.png")

    # A 256px copy for documentation and store listings.
    save_png(master.resize((256, 256), Image.Resampling.LANCZOS), ASSETS / "app_icon_256.png")
    print("Generated Trioload icons.")


if __name__ == "__main__":
    main()
