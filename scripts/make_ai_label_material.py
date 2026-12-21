# -*- coding: utf-8 -*-
"""Build the AI-generated-content labeling material for AppGallery review.

Outputs into docs/ai-labeling/:
  - 01-译文显式标识.jpg
  - 02-设置页AI标识说明.jpg
  - 人工智能生成合成内容标识说明.pdf
  - ai-labeling-materials-v0.2.7.zip   (PDF + JPGs; only allowed file types)
"""

from __future__ import annotations

import zipfile
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "docs/ai-labeling"
SRC = OUT / "source"

FONT_REG = "C:/Windows/Fonts/msyh.ttc"
FONT_BOLD = "C:/Windows/Fonts/msyhbd.ttc"
PAGE = (1240, 1754)

TITLE = "译耳同传 人工智能生成合成内容标识说明"
META = [
    "应用名称：译耳同传",
    "应用包名：com.yiertongchuan.interpreter",
    "应用版本：0.2.7（versionCode 1000008）",
    "开发者：徐志伟",
    "说明日期：2026 年 12 月 21 日",
]

BODY = [
    ("一、AI 生成合成服务说明", True),
    "本应用涉及人工智能生成合成服务，具体包括：",
    "1. 文本生成：通过机器翻译 / 大语言模型（MyMemory、百度翻译、智谱 GLM、DeepSeek 或用户自定义 OpenAI 兼容服务）生成译文文本。",
    "2. 语音合成：使用系统内置 TTS 将译文朗读为合成语音。",
    "（语音识别为将语音转为文字，不属于生成合成内容；本应用不提供人脸合成、声音克隆、合成人物、图片/视频生成等功能。）",
    ("二、显式标识（应用内持续可见）", True),
    "1. 译文卡片顶部固定显示：“AI 生成译文 · 仅供参考”。",
    "2. 每段译文正文下方显示：“以上内容由人工智能生成合成（AI 生成），仅供参考”。",
    "3. 历史记录中每条已生成译文显示“AI 生成译文”标签。",
    "4. 朗读译文时显示“AI 合成语音朗读中”。",
    "5. 页面底部常驻提示：“语音识别与译文由 AI 生成，仅供参考”。",
    "6. 设置页展示 AI 内容标识说明：译文为 AI 生成文本、朗读为 AI 合成语音，本应用不提供生成内容的文件导出或下载。",
    ("三、隐式标识（文件元数据）说明", True),
    "本应用不提供 AI 生成文本、音频、图片、视频等内容的文件导出、下载、另存为文件或分享到应用外等功能；生成内容仅在应用界面内展示并由系统 TTS 朗读，不生成可对外传播的 AI 内容文件。因此本应用不涉及 AI 生成合成内容文件的元数据隐式标识及文件完整覆盖式标识。",
    ("四、依据", True),
    "《中华人民共和国网络安全法》《人工智能生成合成内容标识办法》《网络安全技术 人工智能生成合成内容标识方法》等法律法规及标准要求。",
]

CAPTIONS = [
    ("01-translation-label.png", "01-译文显式标识.jpg",
     "图 1  应用内译文显式标识（译文卡片“AI 生成译文 · 仅供参考”、译文下方“以上内容由人工智能生成合成（AI 生成），仅供参考”、历史记录“AI 生成译文”标签、底部常驻提示）"),
    ("02-settings-label.png", "02-设置页AI标识说明.jpg",
     "图 2  设置页“AI 内容标识”说明（AI 生成文本 / AI 合成语音 / 不提供文件导出或下载）"),
]


def font(size: int, bold: bool = False) -> ImageFont.FreeTypeFont:
    return ImageFont.truetype(FONT_BOLD if bold else FONT_REG, size)


def wrap_lines(draw: ImageDraw.ImageDraw, text: str, fnt, max_width: int) -> list[str]:
    lines: list[str] = []
    cur = ""
    for ch in text:
        if ch == "\n":
            lines.append(cur)
            cur = ""
            continue
        if draw.textlength(cur + ch, font=fnt) > max_width and cur:
            lines.append(cur)
            cur = ch
        else:
            cur += ch
    if cur:
        lines.append(cur)
    return lines


def build_text_page() -> Image.Image:
    page = Image.new("RGB", PAGE, "white")
    d = ImageDraw.Draw(page)
    x = 90
    max_w = PAGE[0] - 2 * x
    y = 90

    f_title = font(44, True)
    d.text((x, y), TITLE, font=f_title, fill=(10, 25, 45))
    y += 86

    f_meta = font(24)
    for line in META:
        d.text((x, y), line, font=f_meta, fill=(40, 55, 75))
        y += 40
    y += 18

    f_body = font(25)
    f_head = font(28, True)
    line_h = 40

    for item in BODY:
        if isinstance(item, tuple):
            y += 14
            d.text((x, y), item[0], font=f_head, fill=(10, 60, 110))
            y += 48
        else:
            for ln in wrap_lines(d, item, f_body, max_w):
                d.text((x, y), ln, font=f_body, fill=(25, 30, 40))
                y += line_h
            y += 6
    d.text((x, PAGE[1] - 50), "译耳同传 · 人工智能生成合成内容标识材料", font=font(18), fill=(130, 140, 150))
    return page


def build_shot_page(src_name: str, caption: str) -> Image.Image:
    page = Image.new("RGB", PAGE, "white")
    d = ImageDraw.Draw(page)
    shot = Image.open(SRC / src_name).convert("RGB")
    max_h = 1380
    max_w = 1080
    scale = min(max_w / shot.width, max_h / shot.height)
    shot = shot.resize((int(shot.width * scale), int(shot.height * scale)), Image.LANCZOS)
    px = (PAGE[0] - shot.width) // 2
    py = 70
    page.paste(shot, (px, py))
    d.rectangle([px - 1, py - 1, px + shot.width, py + shot.height], outline=(180, 190, 200))

    f = font(23)
    y = py + shot.height + 26
    for ln in wrap_lines(d, caption, f, PAGE[0] - 140):
        d.text((70, y), ln, font=f, fill=(30, 40, 55))
        y += 36
    return page


def main() -> int:
    OUT.mkdir(parents=True, exist_ok=True)
    # JPG copies (the upload zip may only contain JPG/JPEG/BMP/PDF)
    jpgs = []
    for png_name, jpg_name, _caption in CAPTIONS:
        im = Image.open(SRC / png_name).convert("RGB")
        jp = OUT / jpg_name
        im.save(jp, "JPEG", quality=90)
        jpgs.append(jp)
        print("jpg:", jp.relative_to(ROOT), jp.stat().st_size)

    pages = [build_text_page()]
    for _png, _jpg, caption in CAPTIONS:
        pages.append(build_shot_page(_png, caption))

    pdf = OUT / "人工智能生成合成内容标识说明.pdf"
    pages[0].save(pdf, "PDF", resolution=150.0, save_all=True, append_images=pages[1:])
    print("pdf:", pdf.relative_to(ROOT), pdf.stat().st_size)

    zpath = OUT / "ai-labeling-materials-v0.2.7.zip"
    with zipfile.ZipFile(zpath, "w", zipfile.ZIP_DEFLATED) as z:
        z.write(pdf, pdf.name)
        for jp in jpgs:
            z.write(jp, jp.name)
    print("zip:", zpath.relative_to(ROOT), zpath.stat().st_size, [n for n in zipfile.ZipFile(zpath).namelist()])
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
