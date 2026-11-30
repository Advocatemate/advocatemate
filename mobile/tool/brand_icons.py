"""Generates the launcher icons and the native launch-screen images from the brand badge.

Run from mobile/:  python tool/brand_icons.py
Needs Pillow. Sources: assets/images/app_icon.png (512 px, badge on a dark square) and
assets/fonts/Inter-*.ttf. Outputs Android mipmaps/drawables and iOS AppIcon images.

* Launcher icon: the round gold badge on a WHITE tile. A plain (non-adaptive) icon on purpose: launchers
  such as OnePlus's put adaptive icons on their own dark plate, which hid the white background.
* Launch screen: the badge on brand navy with no tile, "AdvocateMate" (white + gold) at the bottom.
"""

from __future__ import annotations

import json
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[1]
RES = ROOT / "android/app/src/main/res"
IOS = ROOT / "ios/Runner/Assets.xcassets/AppIcon.appiconset"
WHITE = (255, 255, 255, 255)
GOLD = (212, 175, 90, 255)
DENSITIES = {"mdpi": 1, "hdpi": 1.5, "xhdpi": 2, "xxhdpi": 3, "xxxhdpi": 4}


def badge() -> Image.Image:
    """The round badge (gold ring and everything inside it), transparent outside, cut from app_icon.png."""
    src = Image.open(ROOT / "assets/images/app_icon.png").convert("RGBA")
    r, g, b, _ = src.split()
    # gold pixels: red well above blue
    gold = ImageChops.subtract(r, b).point(lambda v: 255 if v > 60 else 0)
    left, top, right, bottom = gold.getbbox()
    size = max(right - left, bottom - top) + 4
    cx, cy = (left + right) / 2, (top + bottom) / 2
    box = (round(cx - size / 2), round(cy - size / 2), round(cx + size / 2), round(cy + size / 2))
    crop = src.crop(box)
    # anti-aliased circular mask (drawn 4x, then reduced)
    big = Image.new("L", (size * 4, size * 4), 0)
    ImageDraw.Draw(big).ellipse((0, 0, size * 4 - 1, size * 4 - 1), fill=255)
    crop.putalpha(big.resize((size, size), Image.LANCZOS))
    return crop


def placed(b: Image.Image, canvas: int, diameter: float, background=(0, 0, 0, 0)) -> Image.Image:
    out = Image.new("RGBA", (canvas, canvas), background)
    d = round(diameter)
    out.alpha_composite(b.resize((d, d), Image.LANCZOS), ((canvas - d) // 2, (canvas - d) // 2))
    return out


def wordmark(height_px: int) -> Image.Image:
    """"AdvocateMate" in Inter Bold: "Advocate" white, "Mate" gold (as in the app header)."""
    font = ImageFont.truetype(str(ROOT / "assets/fonts/Inter-Bold.ttf"), height_px)
    a, m = "Advocate", "Mate"
    wa, wm = font.getlength(a), font.getlength(m)
    asc, desc = font.getmetrics()
    img = Image.new("RGBA", (round(wa + wm) + 4, asc + desc + 4), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.text((2, 2), a, font=font, fill=WHITE)
    d.text((2 + wa, 2), m, font=font, fill=GOLD)
    return img


def branding(scale: float) -> Image.Image:
    """Android 12+ draws the branding image in a 200 x 80 dp box and stretches it to fit, so the wordmark
    sits centred in a canvas of exactly that shape."""
    w, h = round(200 * scale), round(80 * scale)
    canvas = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    mark = wordmark(round(30 * scale))
    if mark.width > w:
        mark = mark.resize((w, round(mark.height * w / mark.width)), Image.LANCZOS)
    canvas.alpha_composite(mark, ((w - mark.width) // 2, (h - mark.height) // 2))
    return canvas


def main() -> None:
    b = badge()
    print("badge source", b.size)

    for name, scale in DENSITIES.items():
        mip, draw = RES / f"mipmap-{name}", RES / f"drawable-{name}"
        mip.mkdir(exist_ok=True)
        draw.mkdir(exist_ok=True)
        # Launcher icon (48 dp): white tile, badge at 72 % (white still shows when a launcher crops to a circle).
        px = round(48 * scale)
        placed(b, px, px * 0.72, WHITE).convert("RGB").save(mip / "ic_launcher.png")
        (mip / "ic_launcher_foreground.png").unlink(missing_ok=True)  # no adaptive icon (see above)
        # Android 12+ splash icon (240 dp canvas shown through a 160 dp circle): badge 148 dp.
        px = round(240 * scale)
        placed(b, px, 148 * scale).save(draw / "splash_icon.png")
        # Pre-12 splash: badge 132 dp, and the wordmark 30 dp tall.
        px = round(132 * scale)
        placed(b, px, px).save(draw / "splash_mark.png")
        branding(scale).save(draw / "splash_branding.png")

    # Old single-density splash mark (replaced by the per-density ones above).
    (RES / "drawable/splash_mark.png").unlink(missing_ok=True)

    for f in (RES / "mipmap-anydpi-v26").glob("ic_launcher*.xml"):
        f.unlink()

    # iOS app icons: white, no transparency (the system rounds the corners).
    contents = json.loads((IOS / "Contents.json").read_text(encoding="utf-8"))
    for img in contents["images"]:
        if "filename" not in img:
            continue
        pts = float(img["size"].split("x")[0])
        px = round(pts * int(img["scale"].rstrip("x")))
        placed(b, px, px * 0.80, WHITE).convert("RGB").save(IOS / img["filename"])
    print("done")


if __name__ == "__main__":
    main()
