"""mockup.py: 1-bit mockups of the play screen in two palettes (SKILL §9).
    python3 mockup.py  ->  ../art/mockup-<palette>.png (400x240, plus a 2x sheet)"""
import os, re
from PIL import Image, ImageDraw, ImageFont
import build_puzzles as BP
from hashisolve import Map

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "art")
F = "/System/Library/Fonts/Supplemental/Futura.ttc"


def font(sz, idx=4):
    return ImageFont.truetype(F, sz, index=idx)


def dither(img, box, pat):
    x0, y0, x1, y1 = box
    px = img.load()
    for y in range(max(0, y0), min(240, y1)):
        for x in range(max(0, x0), min(400, x1)):
            px[x, y] = 255 if pat(x, y) else 0


def render(palette, maps):
    rows = maps["rows"]
    M = Map(rows)
    ans = M.answer()
    w, h = len(rows[0]), len(rows)
    cs = 27
    x0, y0 = (304 - w * cs) // 2, (240 - h * cs) // 2
    img = Image.new("L", (400, 240), 0)
    d = ImageDraw.Draw(img)
    night = palette == "night"
    # sea
    if night:
        dither(img, (0, 0, 304, 240), lambda x, y: (x * 7 + y * 13) % 53 == 0)
        for k in range(40):
            xx, yy = (k * 89) % 300, (k * 47) % 236
            d.line([xx, yy, xx + 3, yy], fill=255)
    else:
        dither(img, (0, 0, 304, 240), lambda x, y: not ((x + 2 * y) % 8 == 0 and y % 4 == 0))
        for k in range(40):
            xx, yy = (k * 89) % 300, (k * 47) % 236
            d.arc([xx, yy, xx + 6, yy + 4], 200, 340, fill=0)
    ink = 255 if night else 0
    paper = 0 if night else 255

    def ctr(r, c): return x0 + c * cs + cs // 2, y0 + r * cs + cs // 2
    # bridges: first half of the answer down
    k = 0
    for e, (i, j, horiz, cells) in enumerate(M.edges):
        if ans[e] <= 0: continue
        k += 1
        if k > len(M.edges) // 3: continue
        (ri, ci, _), (rj, cj, _) = M.isl[i], M.isl[j]
        ax, ay = ctr(ri, ci); bx, by = ctr(rj, cj)
        offs = [0] if ans[e] == 1 else [-4, 4]
        for o in offs:
            if horiz:
                d.rectangle([ax, ay + o - 2, bx, ay + o + 2], fill=paper)
                d.line([ax, ay + o - 2, bx, ay + o - 2], fill=ink); d.line([ax, ay + o + 2, bx, ay + o + 2], fill=ink)
                for x in range(ax, bx, 3): d.line([x, ay + o - 2, x, ay + o + 2], fill=ink)
            else:
                d.rectangle([ax + o - 2, ay, ax + o + 2, by], fill=paper)
                d.line([ax + o - 2, ay, ax + o - 2, by], fill=ink); d.line([ax + o + 2, ay, ax + o + 2, by], fill=ink)
                for y in range(ay, by, 3): d.line([ax + o - 2, y, ax + o + 2, y], fill=ink)
    # selected span: dashed channel
    sel = next(e for e, E in enumerate(M.edges) if ans[e] == 0 or True)
    sel = len(M.edges) // 2
    i, j, horiz, cells = M.edges[sel]
    (ri, ci, _), (rj, cj, _) = M.isl[i], M.isl[j]
    ax, ay = ctr(ri, ci); bx, by = ctr(rj, cj)
    if horiz:
        for x in range(ax, bx, 6): d.line([x, ay - 7, x + 3, ay - 7], fill=ink); d.line([x, ay + 7, x + 3, ay + 7], fill=ink)
    else:
        for y in range(ay, by, 6): d.line([ax - 7, y, ax - 7, y + 3], fill=ink); d.line([ax + 7, y, ax + 7, y + 3], fill=ink)
    # islands
    fnt = font(15)
    full = set()
    for kk, (r, c, n) in enumerate(M.isl):
        s = sum(max(0, ans[e]) for e in M.of[kk] if e < len(ans))
        cx, cy = ctr(r, c)
        R = cs // 2 - 1
        isfull = kk % 4 == 0
        d.ellipse([cx - R - 2, cy - R - 2, cx + R + 2, cy + R + 2], fill=paper)
        if isfull:
            d.ellipse([cx - R, cy - R, cx + R, cy + R], fill=ink)
            col = paper
        else:
            d.ellipse([cx - R, cy - R, cx + R, cy + R], fill=paper, outline=ink, width=2)
            col = ink
        tw = d.textlength(str(n), font=fnt)
        d.text((cx - tw / 2, cy - 10), str(n), font=fnt, fill=col)
    # cursor island
    cx, cy = ctr(ri, ci)
    d.ellipse([cx - cs // 2 - 4, cy - cs // 2 - 4, cx + cs // 2 + 4, cy + cs // 2 + 4], outline=ink, width=3)
    # panel
    d.rectangle([306, 0, 400, 240], fill=0)
    d.line([306, 0, 306, 240], fill=255)
    # a winch drum
    d.ellipse([322, 18, 384, 80], outline=255, width=3)
    d.ellipse([343, 39, 363, 59], fill=255)
    d.line([353, 49, 380, 30], fill=255, width=3)
    d.text((353, 92), "14", font=font(26), fill=255, anchor="mt")
    d.text((353, 124), "to go", font=font(12), fill=255, anchor="mt")
    d.text((396, 196), "REEF 7", font=font(11), fill=255, anchor="ra")
    d.text((396, 212), "1:42", font=font(15), fill=255, anchor="ra")
    return img


def main():
    os.makedirs(OUT, exist_ok=True)
    maps = BP.parse(open(os.path.join(HERE, "puzzles", "reef.txt")).read(), "reef")
    p = maps[9]
    sheet = Image.new("L", (800, 240), 0)
    for k, pal in enumerate(("chart", "night")):
        im = render(pal, p).point(lambda v: 255 if v > 127 else 0).convert("1")
        im.save(os.path.join(OUT, "mockup-%s.png" % pal))
        sheet.paste(im.convert("L"), (k * 400, 0))
    sheet = sheet.resize((1600, 480), Image.NEAREST)
    sheet.save(os.path.join(OUT, "mockup-sheet.png"))
    print("wrote", OUT)


if __name__ == "__main__":
    main()
