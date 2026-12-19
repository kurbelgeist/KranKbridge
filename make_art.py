#!/usr/bin/env python3
"""Baked art for KranKbridge: the title backdrop (400x240: a night sea with
wave dashes, a lighthouse on a rock throwing its beam, the lettering and a
plank bridge between two islands), the launcher card (350x155), icon (32x32)
and launch image. Pure 1-bit. The title leaves x>=196 for the live attract
chart that Ui.title draws on top.

    python3 make_art.py
"""
import os
from PIL import Image, ImageDraw, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "source", "images", "launcher")
TITLE_FONT = "/System/Library/Fonts/Supplemental/Futura.ttc"
SAND = [0xFF, 0xBB, 0xFF, 0xEE] * 2
BEAM = [0x88, 0x00, 0x22, 0x00] * 2
GREY = [0xAA, 0x55] * 4


def pattern(img, mask, pat):
    px, mp = img.load(), mask.load()
    w, h = img.size
    for y in range(h):
        row = pat[y % 8]
        for x in range(w):
            if mp[x, y]:
                px[x, y] = 255 if (row >> (7 - x % 8)) & 1 else 0


def waves(d, x0, y0, x1, y1, count=50, seed=1):
    for i in range(1, count):
        x = x0 + (i * 97 + seed * 31) % (x1 - x0)
        y = y0 + (i * 53 + i * i) % (y1 - y0)
        w = 3 + i % 4
        d.line([x, y, x + w, y], fill=255)
        d.point((x + w + 1, y - 1), fill=255)


def stars(d, w, maxy, count=40):
    for i in range(1, count):
        d.point(((i * 89) % w, (i * 37) % maxy), fill=255)


def island(img, d, cx, cy, r, n=None, font=None):
    d.ellipse([cx - r - 2, cy - r - 2, cx + r + 2, cy + r + 2], fill=0)
    m = Image.new("L", img.size, 0)
    ImageDraw.Draw(m).ellipse([cx - r, cy - r, cx + r, cy + r], fill=255)
    pattern(img, m, SAND)
    d.ellipse([cx - r + 2, cy - r + 2, cx + r - 2, cy + r - 2], fill=255)
    if n is not None:
        d.text((cx, cy + 1), str(n), font=font, fill=0, anchor="mm")


def plank(d, x0, x1, y, half=4):
    d.rectangle([x0, y - half, x1, y + half], fill=255)
    for x in range(x0 + 2, x1, 5):
        d.line([x, y - half + 2, x, y + half - 2], fill=0)


def lighthouse(img, d, x, base, h, beam=0):
    top = base - h
    if beam:
        m = Image.new("L", img.size, 0)
        ImageDraw.Draw(m).polygon([(x, top + 6), (x + beam, top + 2), (x + beam, top + 70)], fill=255)
        pattern(img, m, BEAM)
    # rock
    d.polygon([(x - 22, base + 8), (x - 12, base - 4), (x + 10, base - 6), (x + 24, base + 8)], fill=255)
    m = Image.new("L", img.size, 0)
    ImageDraw.Draw(m).polygon([(x - 18, base + 7), (x - 11, base - 2), (x + 9, base - 4), (x + 20, base + 7)], fill=255)
    pattern(img, m, GREY)
    # tower: a tapering column with two black bands
    d.polygon([(x - 9, base - 3), (x + 9, base - 3), (x + 6, top + 12), (x - 6, top + 12)], fill=255)
    for k in (0.3, 0.65):
        y = int(base - 3 - (h - 15) * k)
        d.rectangle([x - 9, y, x + 9, y + 5], fill=0)
    d.rectangle([x - 8, top + 10, x + 8, top + 13], fill=255)
    d.rectangle([x - 6, top + 2, x + 6, top + 10], fill=255)
    d.rectangle([x - 4, top + 4, x + 4, top + 8], fill=0)
    d.rectangle([x - 2, top + 5, x + 2, top + 7], fill=255)
    d.polygon([(x - 7, top + 2), (x + 7, top + 2), (x, top - 5)], fill=255)


def title():
    img = Image.new("L", (400, 240), 0)
    d = ImageDraw.Draw(img)
    stars(d, 196, 100)
    waves(d, 0, 120, 196, 236, 40)
    d.text((14, 16), "KranKbridge", font=ImageFont.truetype(TITLE_FONT, 34, index=4), fill=255)
    d.text((16, 58), "wind the planks across", font=ImageFont.truetype(TITLE_FONT, 13), fill=255)
    lighthouse(img, d, 150, 182, 74)
    f = ImageFont.truetype(TITLE_FONT, 15, index=4)
    plank(d, 46, 96, 150)
    island(img, d, 34, 150, 13, 2, f)
    island(img, d, 108, 150, 13, 3, f)
    return img.point(lambda v: 255 if v > 127 else 0).convert("1")


def card():
    img = Image.new("L", (350, 155), 0)
    d = ImageDraw.Draw(img)
    stars(d, 350, 70, 30)
    waves(d, 0, 90, 350, 152, 40, 3)
    lighthouse(img, d, 300, 138, 92, beam=-140)
    f = ImageFont.truetype(TITLE_FONT, 17, index=4)
    plank(d, 40, 112, 120, 5)
    plank(d, 140, 210, 120, 5)
    island(img, d, 28, 120, 16, 1, f)
    island(img, d, 126, 120, 16, 4, f)
    island(img, d, 224, 120, 16, 2, f)
    d.text((14, 14), "KranKbridge", font=ImageFont.truetype(TITLE_FONT, 40, index=4), fill=255)
    return img.point(lambda v: 255 if v > 127 else 0).convert("1")


def launch():
    img = title().convert("L")
    d = ImageDraw.Draw(img)
    waves(d, 196, 0, 400, 236, 50, 7)
    f = ImageFont.truetype(TITLE_FONT, 20, index=4)
    for (x0, x1, y) in ((230, 300, 70), (316, 380, 160)):
        plank(d, x0, x1, y, 5)
    plank_v = (300, 86, 144)
    d.rectangle([plank_v[0] - 5, plank_v[1], plank_v[0] + 5, plank_v[2]], fill=255)
    for y in range(plank_v[1] + 2, plank_v[2], 5):
        d.line([plank_v[0] - 3, y, plank_v[0] + 3, y], fill=0)
    island(img, d, 216, 70, 17, 1, f)
    island(img, d, 300, 70, 17, 3, f)
    island(img, d, 300, 160, 17, 4, f)
    island(img, d, 392, 160, 17, 2, f)
    return img.point(lambda v: 255 if v > 127 else 0).convert("1")


def icon():
    img = Image.new("L", (32, 32), 255)
    d = ImageDraw.Draw(img)
    d.ellipse([0, 10, 11, 21], fill=0)
    d.ellipse([20, 10, 31, 21], fill=0)
    d.rectangle([10, 12, 21, 19], fill=0)
    for x in range(12, 21, 3):
        d.line([x, 14, x, 17], fill=255)
    return img.convert("1")


def main():
    os.makedirs(OUT, exist_ok=True)
    title().save(os.path.join(HERE, "source", "images", "title.png"))
    card().save(os.path.join(OUT, "card.png"))
    launch().save(os.path.join(OUT, "launchImage.png"))
    icon().save(os.path.join(OUT, "icon.png"))
    print("art ->", OUT)


if __name__ == "__main__":
    main()
