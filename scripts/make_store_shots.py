# -*- coding: utf-8 -*-
"""Build 1080x1920 AppGallery phone screenshots from real device captures.

Each output is a 9:16 marketing canvas: brand background, headline, and the
actual app screenshot inside a rounded phone frame. Re-run after replacing the
files in docs/store/source/.
"""

from __future__ import annotations

import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = Path(__file__).resolve().parent.parent
SRC = ROOT / "docs/store/source"
OUT = ROOT / "docs/store/phone"

W, H = 1080, 1920
BG_TOP = (10, 20, 34)
BG_BOTTOM = (6, 12, 22)
GLOW = (30, 110, 150)
ACCENT = (90, 209, 255)

FONT_BOLD = "C:/Windows/Fonts/msyhbd.ttc"
FONT_REG = "C:/Windows/Fonts/msyh.ttc"

SHOTS = [
    ("zh-en.png", "01-zh-en.png", "中英双向 · 实时同传", "中文进，英文出，字幕语音同步"),
    ("settings.png", "02-channels.png", "翻译通道，自由切换", "GLM 免费 · 百度 · DeepSeek · 自定义"),
    ("en-zh.png", "03-en-zh.png", "开口即译，字幕同步", "英文进，中文出，全程免手动"),
]


def background() -> Image.Image:
    y, x = np.mgrid[0:H, 0:W].astype(np.float32)
    xn = x / (W - 1)
    yn = y / (H - 1)

    t = np.clip(yn * 0.8 + xn * 0.2, 0, 1)[..., None]
    img = np.array(BG_TOP, dtype=np.float32) * (1 - t) + np.array(BG_BOTTOM, dtype=np.float32) * t

    # cyan glow behind the phone
    cx, cy, r = 0.5, 0.44, 0.62
    d = np.sqrt((xn - cx) ** 2 + ((yn - cy) * 0.85) ** 2) / r
    glow = np.clip(1 - d, 0, 1) ** 2
    img = img + (np.array(GLOW, dtype=np.float32) - img) * (glow[..., None] * 0.42)

    # vignette
    vx = np.clip((xn - 0.5) * 2, -1, 1)
    vy = np.clip((yn - 0.5) * 2, -1, 1)
    vig = np.clip(1 - 0.35 * (vx ** 2 + vy ** 2), 0.6, 1)[..., None]
    img = img * vig
    return Image.fromarray(np.clip(img, 0, 255).astype(np.uint8), "RGB").convert("RGBA")


def draw_text(draw: ImageDraw.ImageDraw, xy, text: str, size: int, color, bold: bool = False):
    font = ImageFont.truetype(FONT_BOLD if bold else FONT_REG, size)
    draw.text(xy, text, font=font, fill=color, anchor="mm")


def phone(shot_path: Path) -> Image.Image:
    shot = Image.open(shot_path).convert("RGB")
    pw, ph = 620, 1400
    shot = shot.resize((pw, ph), Image.LANCZOS)

    radius = 44
    mask = Image.new("L", (pw, ph), 0)
    ImageDraw.Draw(mask).rounded_rectangle([0, 0, pw - 1, ph - 1], radius=radius, fill=255)
    shot.putalpha(mask)

    framed = Image.new("RGBA", (pw + 12, ph + 12), (0, 0, 0, 0))
    ImageDraw.Draw(framed).rounded_rectangle(
        [0, 0, pw + 11, ph + 11], radius=radius + 6, fill=(18, 38, 60, 255))
    framed.paste(shot, (6, 6), shot)
    return framed


def build(source: str, target: str, title: str, subtitle: str):
    canvas = background()
    draw = ImageDraw.Draw(canvas)

    draw_text(draw, (W / 2, 92), "译耳同传 · YierTong", 26, (111, 134, 166))
    draw_text(draw, (W / 2, 168), title, 60, (244, 248, 255), bold=True)
    draw_text(draw, (W / 2, 244), subtitle, 30, (157, 179, 209))

    art = phone(SRC / source)
    x = (W - art.width) // 2
    y = 316

    # soft shadow
    shadow = Image.new("RGBA", (art.width + 80, art.height + 80), (0, 0, 0, 0))
    ImageDraw.Draw(shadow).rounded_rectangle(
        [40, 40, 40 + art.width, 40 + art.height], radius=60, fill=(0, 0, 0, 150))
    shadow = shadow.filter(ImageFilter.GaussianBlur(26))
    canvas.alpha_composite(shadow, (x - 40, y - 20))
    canvas.alpha_composite(art, (x, y))

    draw_text(draw, (W / 2, 1800), "中英双向 · 实时字幕 · 语音朗读", 24, (94, 118, 145))

    OUT.mkdir(parents=True, exist_ok=True)
    path = OUT / target
    canvas.convert("RGB").save(path, "PNG", optimize=True)
    print(f"  {path.relative_to(ROOT)}  {canvas.width}x{canvas.height}  {path.stat().st_size/1024:.0f} KB")


def main() -> int:
    if not SRC.exists():
        print(f"missing source dir: {SRC}", file=sys.stderr)
        return 1
    for source, target, title, subtitle in SHOTS:
        if not (SRC / source).exists():
            print(f"missing source: {source}", file=sys.stderr)
            return 1
        build(source, target, title, subtitle)
    return 0


if __name__ == "__main__":
    sys.exit(main())
