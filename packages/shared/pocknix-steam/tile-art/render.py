#!/usr/bin/env python3
"""Renders the default Steam art for Pocknix's own tiles into this folder. Not installed: run it
by hand when a tile is added or renamed, and commit the PNGs.

Per tile, named after its manifest (steam-dolphin.conf -> steam-dolphin*), as Steam names grid art:
  <key>p.png 600x900 portrait capsule, <key>.png 920x430 wide capsule, <key>_hero.png 1920x620
  banner, <key>_logo.png 800x400 (transparent, drawn over the hero), <key>_icon.png 256x256.
The icons are the projects' own (pocknix-store/icons, see CREDITS); Store and Tools use Breeze.
Needs python-pillow, rsvg-convert (librsvg) and Noto Sans; on a Pocknix device the defaults
below are right, elsewhere set BREEZE and NOTO.
"""
import os
import subprocess
import tempfile

from PIL import Image, ImageDraw, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
STORE = os.path.join(HERE, "../../pocknix-store/icons")
BREEZE = os.environ.get("BREEZE", "/usr/share/icons/breeze/apps/48")
NOTO = os.environ.get("NOTO", "/usr/share/fonts/noto")
FONT_B = os.path.join(NOTO, "NotoSans-Bold.ttf")
FONT_R = os.path.join(NOTO, "NotoSans-Regular.ttf")

# manifest, title, subtitle, icon, gradient top, gradient bottom
TILES = [
    ("store", "Pocknix Store", "Emulators and extras", f"{BREEZE}/system-software-install.svg", "#2d6a8f", "#0b1c26"),
    ("tools", "Pocknix Tools", "Updates and settings", f"{BREEZE}/preferences-system.svg", "#4a5563", "#111418"),
    ("moonlight", "Moonlight", "Play games streamed from your PC", f"{STORE}/moonlight.svg", "#3c3c78", "#0f0f22"),
    ("steam-armsx2", "ARMSX2", "PlayStation 2", f"{STORE}/armsx2.png", "#1f3fa8", "#0a1233"),
    ("steam-azahar", "Azahar", "Nintendo 3DS", f"{STORE}/azahar.svg", "#b8322f", "#2e0b0b"),
    ("steam-cemu", "Cemu", "Wii U", f"{STORE}/cemu.png", "#1d8fb8", "#082633"),
    ("steam-dolphin", "Dolphin", "GameCube / Wii", f"{STORE}/dolphin.svg", "#5a3fa0", "#1a1033"),
    ("steam-esde", "ES-DE", "Game library", f"{STORE}/esde.svg", "#a83a3a", "#260c0c"),
    ("steam-ppsspp", "PPSSPP", "PSP", f"{STORE}/ppsspp.svg", "#2a6fb0", "#0b1f33"),
    ("steam-retroarch", "RetroArch", "Retro consoles", f"{STORE}/retroarch.svg", "#3b3b3b", "#101010"),
    ("steam-rpcs3", "RPCS3", "PlayStation 3", f"{STORE}/rpcs3.svg", "#3a3a3a", "#0a0a0a"),
    ("steam-srm", "Steam ROM Manager", "Add ROMs to Steam", f"{STORE}/srm.svg", "#2a475e", "#0d1620"),
    ("steam-vita3k", "Vita3K", "PlayStation Vita", f"{STORE}/vita3k.svg", "#2c5fa8", "#0a1830"),
    ("steam-xemu", "xemu", "Xbox", f"{STORE}/xemu.svg", "#2f8a2f", "#0b240b"),
]


def rgb(h):
    h = h.lstrip("#")
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))


def load(path):
    """The icon cropped to its visible pixels; native size for a raster (never upscaled past 3x)."""
    if path.endswith(".svg"):
        with tempfile.NamedTemporaryFile(suffix=".png") as tmp:
            subprocess.run(["rsvg-convert", "-w", "1024", "-a", "-o", tmp.name, path], check=True)
            im, native = Image.open(tmp.name).convert("RGBA"), None
    else:
        im = Image.open(path).convert("RGBA")
        native = im.size
    bb = im.getbbox()
    return (im.crop(bb) if bb else im), native


def fit(im, native, bw, bh):
    s = min(bw / im.width, bh / im.height)
    if native:
        s = min(s, 3.0)
    return im.resize((max(1, round(im.width * s)), max(1, round(im.height * s))), Image.LANCZOS)


def gradient(w, h, top, bot, horizontal=False):
    t, b = rgb(top), rgb(bot)
    img = Image.new("RGB", (w, h))
    d = ImageDraw.Draw(img)
    n = w if horizontal else h
    for i in range(n):
        k = i / (n - 1)
        c = tuple(round(t[j] + (b[j] - t[j]) * k) for j in range(3))
        d.line([(i, 0), (i, h)] if horizontal else [(0, i), (w, i)], fill=c)
    return img


def font(draw, text, path, size, maxw):
    while size > 16 and draw.textlength(text, font=ImageFont.truetype(path, size)) > maxw:
        size -= 2
    return ImageFont.truetype(path, size)


def paste_c(img, ic, cx, cy):
    img.paste(ic, (round(cx - ic.width / 2), round(cy - ic.height / 2)), ic)


def render(key, title, sub, icon_path, top, bot):
    icon, native = load(icon_path)
    out = lambda suffix: os.path.join(HERE, f"{key}{suffix}.png")

    img = gradient(600, 900, top, bot)
    d = ImageDraw.Draw(img)
    paste_c(img, fit(icon, native, 340, 340), 300, 370)
    d.text((300, 660), title, font=font(d, title, FONT_B, 64, 550), fill="white", anchor="mm")
    d.text((300, 735), sub, font=font(d, sub, FONT_R, 34, 550), fill=(220, 220, 220), anchor="mm")
    img.save(out("p"), optimize=True)

    img = gradient(920, 430, top, bot, horizontal=True)
    d = ImageDraw.Draw(img)
    paste_c(img, fit(icon, native, 280, 280), 200, 215)
    d.text((380, 190), title, font=font(d, title, FONT_B, 64, 510), fill="white", anchor="lm")
    d.text((382, 262), sub, font=font(d, sub, FONT_R, 32, 510), fill=(220, 220, 220), anchor="lm")
    img.save(out(""), optimize=True)

    # the logo sits on the left of the hero, so the hero only carries a faded icon on the right
    img = gradient(1920, 620, top, bot, horizontal=True).convert("RGBA")
    big = fit(icon, native, 520, 520)
    big.putalpha(big.getchannel("A").point(lambda v: v * 0.18))
    paste_c(img, big, 1500, 310)
    img.convert("RGB").save(out("_hero"), optimize=True)

    img = Image.new("RGBA", (800, 400), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    paste_c(img, fit(icon, native, 200, 200), 400, 120)
    d.text((400, 300), title, font=font(d, title, FONT_B, 96, 780), fill="white", anchor="mm",
           stroke_width=3, stroke_fill=(0, 0, 0, 160))
    img.save(out("_logo"), optimize=True)

    img = Image.new("RGBA", (256, 256), (0, 0, 0, 0))
    paste_c(img, fit(icon, native, 240, 240), 128, 128)
    img.save(out("_icon"), optimize=True)


if __name__ == "__main__":
    for t in TILES:
        render(*t)
        print(t[0])
