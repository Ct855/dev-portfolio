"""生成应用图标。

一次性脚本，产物 assets/app.ico 被 PyInstaller 用 --icon 引用。
想换配色改下面的常量即可，改完重跑一次。
"""

from __future__ import annotations

from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter, ImageOps

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "assets" / "app.ico"

SIZE = 256
BG_DARK = "#11141c"
BG_LIGHT = "#28313f"
STROKE = "#eef2ff"
ACCENT = "#5b8cff"
ACCENT_2 = "#8f7bff"


def rounded_mask(size: int, radius: int) -> Image.Image:
    m = Image.new("L", (size, size), 0)
    ImageDraw.Draw(m).rounded_rectangle([0, 0, size - 1, size - 1],
                                        radius=radius, fill=255)
    return m


def build() -> Image.Image:
    # 对角渐变作底，比纯色更耐看
    grad = Image.linear_gradient("L").rotate(-38, resample=Image.BICUBIC, expand=False)
    bg = ImageOps.colorize(grad, black=BG_DARK, white=BG_LIGHT).convert("RGBA")

    # 内发光：中间稍亮，四周压暗，图标在任务栏上不糊成一团
    glow = Image.new("L", (SIZE, SIZE), 0)
    ImageDraw.Draw(glow).ellipse([36, 20, SIZE - 36, SIZE - 20], fill=110)
    glow = glow.filter(ImageFilter.GaussianBlur(46))
    lift = Image.new("RGBA", (SIZE, SIZE), (90, 120, 190, 255))
    bg = Image.composite(lift, bg, glow.point(lambda v: int(v * 0.26)))

    bg.putalpha(rounded_mask(SIZE, 56))

    d = ImageDraw.Draw(bg)
    cx, cy = 128, 132
    top, bot = 60, 204
    half = 70

    # 立方体：上三点 + 下三点，对应界面 logo 的那条六边形
    p_top = (cx, top)
    p_left = (cx - half, top + 40)
    p_right = (cx + half, top + 40)
    p_bl = (cx - half, bot - 40)
    p_br = (cx + half, bot - 40)
    p_bot = (cx, bot)

    w = 11
    outline = [p_top, p_right, p_br, p_bot, p_bl, p_left, p_top]
    d.line(outline, fill=STROKE, width=w, joint="curve")
    # 顶面三条棱 + 到底部的中心棱
    d.line([p_left, (cx, cy)], fill=STROKE, width=w)
    d.line([p_right, (cx, cy)], fill=STROKE, width=w)
    d.line([(cx, cy), p_bot], fill=STROKE, width=w)

    # 核心那个点：AI 介入的位置
    r = 21
    d.ellipse([cx - r, cy - r, cx + r, cy + r], fill=ACCENT)
    d.ellipse([cx - r, cy - r, cx + r, cy + r], outline=ACCENT_2, width=4)
    d.ellipse([cx - 7, cy - 10, cx + 3, cy], fill=(255, 255, 255, 190))

    return bg


def main() -> None:
    icon = build()
    OUT.parent.mkdir(parents=True, exist_ok=True)
    sizes = [(16, 16), (24, 24), (32, 32), (48, 48), (64, 64), (128, 128), (256, 256)]
    icon.save(OUT, format="ICO", sizes=sizes)
    icon.resize((256, 256), Image.LANCZOS).save(OUT.with_suffix(".png"))
    print(f"icon -> {OUT}  ({OUT.stat().st_size} bytes)")


if __name__ == "__main__":
    main()
