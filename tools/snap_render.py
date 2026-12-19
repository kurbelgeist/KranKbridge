#!/usr/bin/env python3
"""Rasterise tools/snap.lua's recorded draw calls into 1-bit PNGs, with the
real Playdate fonts (.fnt + glyph table) and the baked images.
    python3 tools/snap_render.py <outdir>"""
import glob
import json
import os
import re
import sys
from PIL import Image, ImageDraw

HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(HERE, "source")
_fonts = {}


def font(path):
    if path in _fonts:
        return _fonts[path]
    base = os.path.join(SRC, path)
    table = glob.glob(base + "-table-*.png")[0]
    cw, ch = map(int, re.search(r"table-(\d+)-(\d+)\.png$", table).groups())
    sheet = Image.open(table).convert("RGBA")
    cols = sheet.size[0] // cw
    widths, order, tracking = {}, [], 0
    for line in open(base + ".fnt", encoding="utf-8"):
        line = line.rstrip("\n")
        m = re.match(r"^tracking=(-?\d+)", line)
        if m:
            tracking = int(m.group(1))
            continue
        m = re.match(r"^(\S+)\t+(-?\d+)$", line)
        if m:
            c = " " if m.group(1) == "space" else m.group(1)
            widths[c] = int(m.group(2))
            order.append(c)
    glyphs = {}
    for i, c in enumerate(order):
        x, y = (i % cols) * cw, (i // cols) * ch
        g = sheet.crop((x, y, x + cw, y + ch))
        glyphs[c] = g.getchannel("A").point(lambda a: 255 if a > 127 else 0) if g.mode == "RGBA" else g
        # glyph ink: black pixels in the table
        px = g.load()
        mask = Image.new("L", (cw, ch), 0)
        mp = mask.load()
        for yy in range(ch):
            for xx in range(cw):
                r, gg, b, a = px[xx, yy]
                if a > 127 and r < 128:
                    mp[xx, yy] = 255
        glyphs[c] = mask
    _fonts[path] = (widths, glyphs, tracking)
    return _fonts[path]


def render(ops):
    c = Image.new("L", (400, 240), 0)
    d = ImageDraw.Draw(c)
    col, lw, mode, pat = 255, 1, "copy", None
    W, B = 255, 0

    def fill_pattern(mask_draw):
        m = Image.new("L", (400, 240), 0)
        mask_draw(ImageDraw.Draw(m))
        mp, cp = m.load(), c.load()
        for yy in range(240):
            row = pat[yy % 8]
            for xx in range(400):
                if mp[xx, yy]:
                    cp[xx, yy] = W if (row >> (7 - xx % 8)) & 1 else B

    for op in ops:
        n, a = op[0], op[1:]
        if n == "clear":
            c.paste(W if a[0] == 1 else B, (0, 0, 400, 240))
        elif n == "setColor":
            col, pat = (W if a[0] == 1 else B), None
        elif n == "setPattern":
            pat = a[0]
        elif n == "setLineWidth":
            lw = int(a[0])
        elif n == "setImageDrawMode":
            mode = a[0]
        elif n in ("fillRect", "drawRect", "fillRoundRect", "drawRoundRect"):
            x, y, w, h = a[:4]
            if w <= 0 or h <= 0:
                continue
            box = (x, y, x + w - 1, y + h - 1)
            r = a[4] if len(a) > 4 else 0
            if n.startswith("fill"):
                if pat:
                    fill_pattern(lambda dd: dd.rounded_rectangle(box, r, fill=255))
                else:
                    d.rounded_rectangle(box, r, fill=col) if r else d.rectangle(box, fill=col)
            else:
                d.rounded_rectangle(box, r, outline=col, width=lw) if r else d.rectangle(box, outline=col, width=lw)
        elif n in ("fillCircleAtPoint", "drawCircleAtPoint"):
            x, y, r = a
            box = (x - r, y - r, x + r, y + r)
            if n[0] == "f":
                if pat:
                    fill_pattern(lambda dd: dd.ellipse(box, fill=255))
                else:
                    d.ellipse(box, fill=col)
            else:
                d.ellipse(box, outline=col, width=lw)
        elif n == "drawLine":
            d.line(a[:4], fill=col, width=lw)
        elif n == "drawPixel":
            d.point(a[:2], fill=col)
        elif n in ("fillTriangle", "drawTriangle"):
            pts = [(a[0], a[1]), (a[2], a[3]), (a[4], a[5])]
            if n[0] == "f":
                d.polygon(pts, fill=col)
            else:
                d.polygon(pts, outline=col)
        elif n == "text":
            path, s, x, y = a
            widths, glyphs, tr = font(path)
            ink = B if mode == "fillBlack" else W
            for chh in s:
                g = glyphs.get(chh)
                if g is not None:
                    c.paste(ink, (int(x), int(y)), g)
                x += widths.get(chh, 8) + tr
        elif n == "img":
            path, x, y = a
            im = Image.open(os.path.join(SRC, path + ".png")).convert("L")
            c.paste(im, (int(x), int(y)))
            d = ImageDraw.Draw(c)
    return c.point(lambda v: 255 if v > 127 else 0)


def main():
    out = sys.argv[1]
    shots = sorted(glob.glob(os.path.join(out, "*.json")))
    ims = []
    for f in shots:
        im = render(json.load(open(f)))
        im.convert("1").save(f[:-5] + ".png")
        ims.append(im)
    cols = 3
    rows = (len(ims) + cols - 1) // cols
    sheet = Image.new("L", (cols * 404, rows * 244), 128)
    for i, im in enumerate(ims):
        sheet.paste(im, ((i % cols) * 404, (i // cols) * 244))
    sheet.save(os.path.join(out, "sheet.png"))
    print("rendered", len(ims), "->", out)


if __name__ == "__main__":
    main()
