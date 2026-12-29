"""Draws the map's own sprite (assets/map/sprite/game[@2x].png + .json): place badges, the slanted name box,
the road shield, the one-way arrow and the tree and ripple patterns. Needs Pillow.

    python3 tool/map/game_sprite.py assets/map/sprite

Every name the style asks for (assets/map/style.json) must be here; test/features/trail/data/map_sprite_test.dart
checks that.
"""
import json, math, sys
from PIL import Image, ImageDraw

INK = "#3d3f5e"; WHITE = "#ffffff"
PARK = "#a8dd9c"; TREE = "#6fbf68"; TREE_D = "#4f9c4c"; WATER = "#9fdbe6"; WAVE = "#ffffff"
SS = 4  # supersampling


def hexc(c):
    return tuple(int(c[i:i + 2], 16) for i in (1, 3, 5)) + (255,)


class Pen:
    """Draws in 1x units onto an image k times bigger (k = pixel ratio), supersampled."""

    def __init__(self, w, h, k, bg=None):
        self.k = k * SS
        self.size = (w * k, h * k)
        self.img = Image.new("RGBA", (w * self.k, h * self.k), hexc(bg) if bg else (0, 0, 0, 0))
        self.d = ImageDraw.Draw(self.img)

    def p(self, pts):
        return [(x * self.k, y * self.k) for x, y in pts]

    def poly(self, pts, fill=None, outline=None, width=1):
        self.d.polygon(self.p(pts), fill=hexc(fill) if fill else None)
        if outline:
            q = self.p(pts + [pts[0]])
            self.d.line(q, fill=hexc(outline), width=round(width * self.k), joint="curve")

    def ellipse(self, box, fill=None, outline=None, width=1):
        x0, y0, x1, y1 = box
        self.d.ellipse([x0 * self.k, y0 * self.k, x1 * self.k, y1 * self.k], fill=hexc(fill) if fill else None,
                       outline=hexc(outline) if outline else None, width=round(width * self.k) if outline else 0)

    def rect(self, box, fill=None, outline=None, width=1, r=0):
        x0, y0, x1, y1 = box
        self.d.rounded_rectangle([x0 * self.k, y0 * self.k, x1 * self.k, y1 * self.k], radius=r * self.k,
                                 fill=hexc(fill) if fill else None, outline=hexc(outline) if outline else None,
                                 width=round(width * self.k) if outline else 0)

    def line(self, pts, fill, width):
        self.d.line(self.p(pts), fill=hexc(fill), width=round(width * self.k), joint="curve")

    def arc(self, box, a0, a1, fill, width):
        x0, y0, x1, y1 = box
        self.d.arc([x0 * self.k, y0 * self.k, x1 * self.k, y1 * self.k], a0, a1, fill=hexc(fill),
                   width=round(width * self.k))

    def done(self):
        return self.img.resize(self.size, Image.LANCZOS)


# --- badge glyphs, drawn around (12, 12) in a 24 x 24 box -------------------------------------------------------
def g_cup(p):
    p.rect((7, 10, 15, 17), WHITE, INK, 1, 1.5); p.arc((12.5, 11, 17.5, 15.5), 270, 90, INK, 1.4)
    p.line([(9.5, 6), (10.5, 8.5)], WHITE, 1.3); p.line([(12.5, 6), (13.5, 8.5)], WHITE, 1.3)
def g_food(p):
    p.line([(9, 6), (9, 18)], WHITE, 1.6); p.line([(7.5, 6), (7.5, 10)], WHITE, 1.1); p.line([(10.5, 6), (10.5, 10)], WHITE, 1.1)
    p.ellipse((13, 6, 17, 13), WHITE); p.line([(15, 12), (15, 18)], WHITE, 1.6)
def g_bar(p):
    p.poly([(7, 7), (17, 7), (12, 13)], WHITE, INK, 0.8); p.line([(12, 13), (12, 17)], WHITE, 1.4); p.line([(9, 17.5), (15, 17.5)], WHITE, 1.4)
def g_shop(p):
    p.rect((7, 11, 17, 18), WHITE, INK, 1)
    for i in range(4):
        p.rect((6 + i * 3, 7, 9 + i * 3, 11), "#ff8a73" if i % 2 == 0 else WHITE, INK, 0.7)
def g_school(p):
    p.poly([(6, 11), (12, 6), (18, 11)], WHITE, INK, 0.9); p.rect((7.5, 11, 16.5, 18), WHITE, INK, 1); p.rect((11, 14, 13, 18), INK)
def g_cross(p):
    p.rect((10, 6.5, 14, 17.5), WHITE); p.rect((6.5, 10, 17.5, 14), WHITE)
def g_temple(p):
    p.poly([(5.5, 10.5), (12, 5.5), (18.5, 10.5)], "#d94f3a", INK, 0.9); p.rect((7.5, 10.5, 16.5, 18), WHITE, INK, 1); p.rect((11, 13.5, 13, 18), INK)
def g_tree(p):
    p.rect((11, 13, 13, 18.5), "#8a5a3c"); p.ellipse((6.5, 5.5, 17.5, 15), "#4f9c4c", INK, 1); p.ellipse((8.5, 7, 11.5, 10), "#c4efb5")
def g_train(p):
    p.rect((7.5, 5.5, 16.5, 16), WHITE, INK, 1, 2.5); p.rect((9.5, 7.5, 14.5, 11), WATER)
    p.line([(9, 18.5), (10.5, 16)], WHITE, 1.4); p.line([(15, 18.5), (13.5, 16)], WHITE, 1.4)
def g_bed(p):
    p.rect((6, 12, 18, 16), WHITE, INK, 0.8); p.rect((6, 8, 8, 18), WHITE); p.ellipse((8.5, 9, 12, 12), WHITE); p.line([(17, 16), (17, 18)], WHITE, 1.5)
def g_star(p):
    pts = []
    for i in range(10):
        a = -math.pi / 2 + i * math.pi / 5; r = 6.5 if i % 2 == 0 else 2.8
        pts.append((12 + r * math.cos(a), 12.3 + r * math.sin(a)))
    p.poly(pts, WHITE, INK, 0.8)
def g_mask(p):
    p.ellipse((6.5, 6.5, 17.5, 17.5), WHITE, INK, 0.9); p.ellipse((9, 9.5, 11, 11.5), INK); p.ellipse((13, 9.5, 15, 11.5), INK)
    p.arc((9, 11, 15, 16), 20, 160, INK, 1.3)
def g_coin(p):
    p.ellipse((6.5, 6.5, 17.5, 17.5), "#ffd45e", INK, 1); p.line([(12, 8.5), (12, 15.5)], INK, 1.4); p.arc((9.5, 9, 14.5, 12.5), 100, 350, INK, 1.2)
def g_ball(p):
    p.ellipse((6.5, 6.5, 17.5, 17.5), WHITE, INK, 1); p.poly([(12, 9), (14.5, 11), (13.5, 14), (10.5, 14), (9.5, 11)], INK)
def g_fuel(p):
    p.rect((7.5, 6.5, 14, 18), WHITE, INK, 1, 1); p.rect((9, 8, 12.5, 11), "#ff8a73"); p.line([(14, 9), (16.5, 11), (16.5, 16)], WHITE, 1.4)
def g_flag(p):
    p.line([(8.5, 6), (8.5, 18.5)], WHITE, 1.5); p.poly([(9, 6.5), (17, 8.5), (9, 11.5)], "#ff8a73", INK, 0.8)
def g_dot(p):
    pass

BADGES = {  # name: (badge colour, glyph)
    "cafe": ("#ff8a73", g_cup), "restaurant": ("#ff8a73", g_food), "bar": ("#ff8ac1", g_bar),
    "shop": ("#ffd45e", g_shop), "school": ("#8fd3ff", g_school), "health": ("#ff9eb5", g_cross),
    "worship": ("#ffb347", g_temple), "park": ("#a8dd9c", g_tree), "transit": ("#9fdbe6", g_train),
    "hotel": ("#c9a7ff", g_bed), "sight": ("#c9a7ff", g_star), "show": ("#c9a7ff", g_mask),
    "money": ("#7fd6a5", g_coin), "sport": ("#ffb08a", g_ball), "fuel": ("#ffd45e", g_fuel),
    "office": ("#b7c4ff", g_flag),
}


def badge(colour, glyph, k):
    p = Pen(24, 24, k)
    p.ellipse((3, 4, 23, 24), INK)            # hard shadow, down and right
    p.ellipse((1.5, 1.5, 21.5, 21.5), colour, INK, 2)
    glyph(PenShift(p, -1, -0.5))
    return p.done()


class PenShift:
    """The glyphs are drawn around (12, 12); the badge's circle sits at (11.5, 11.5)."""
    def __init__(self, p, dx, dy): self.p, self.dx, self.dy = p, dx, dy
    def _pts(self, pts): return [(x + self.dx, y + self.dy) for x, y in pts]
    def _box(self, b): return (b[0] + self.dx, b[1] + self.dy, b[2] + self.dx, b[3] + self.dy)
    def poly(self, pts, *a, **kw): self.p.poly(self._pts(pts), *a, **kw)
    def line(self, pts, *a, **kw): self.p.line(self._pts(pts), *a, **kw)
    def ellipse(self, b, *a, **kw): self.p.ellipse(self._box(b), *a, **kw)
    def rect(self, b, *a, **kw): self.p.rect(self._box(b), *a, **kw)
    def arc(self, b, *a, **kw): self.p.arc(self._box(b), *a, **kw)


def dot(k):
    p = Pen(10, 10, k)
    p.ellipse((2, 3, 9, 10), INK); p.ellipse((1, 1, 8, 8), WHITE, INK, 1.5)
    return p.done()


# The slanted name box: 40 x 26 at 1x, with its hard shadow. Only the flat middle stretches, so the slant stays.
BOX = dict(w=40, h=26, stretchX=[[15, 25]], stretchY=[[9, 14]], content=[9, 4, 30, 19])
def label_box(k):
    p = Pen(BOX["w"], BOX["h"], k)
    p.poly([(9, 3), (39, 3), (33, 25), (3, 25)], "#ff8a73")
    p.poly([(7, 1), (36, 1), (30, 22), (1, 22)], WHITE, INK, 2)
    return p.done()

SHIELD = dict(w=20, h=16, stretchX=[[7, 13]], stretchY=[[6, 10]], content=[4, 3, 16, 13])
def shield(k):
    p = Pen(SHIELD["w"], SHIELD["h"], k)
    p.rect((1.5, 2.5, 19.5, 15.5), INK, r=3); p.rect((0.75, 0.75, 18.5, 14), "#ffd45e", INK, 1.5, 3)
    return p.done()

def arrow(k):
    p = Pen(12, 12, k)
    p.poly([(6, 1.5), (10.5, 7), (7.5, 7), (7.5, 10.5), (4.5, 10.5), (4.5, 7), (1.5, 7)], INK)
    return p.done()

def trees(k):
    p = Pen(32, 32, k, PARK)
    for cx, cy in ((8, 9), (24, 25)):
        p.ellipse((cx - 4, cy - 1, cx + 4, cy + 5), TREE_D)
        p.ellipse((cx - 4.5, cy - 6, cx + 4.5, cy + 2.5), TREE, INK, 0.8)
        p.ellipse((cx - 2.5, cy - 4.5, cx - 0.5, cy - 2.5), "#c4efb5")
    return p.done()

def waves(k):
    p = Pen(32, 32, k, WATER)
    for cx, cy in ((4, 9), (20, 25)):
        for i in range(2):
            p.arc((cx + i * 5, cy, cx + i * 5 + 5, cy + 4), 200, 340, WAVE, 1.3)
    return p.done()


def images(k):
    out = {name: (badge(c, g, k), {}) for name, (c, g) in BADGES.items()}
    out["dot"] = (dot(k), {})
    out["label-box"] = (label_box(k), {key: [[a * k, b * k] for a, b in BOX[key]] for key in ("stretchX", "stretchY")}
                        | {"content": [v * k for v in BOX["content"]]})
    out["shield"] = (shield(k), {key: [[a * k, b * k] for a, b in SHIELD[key]] for key in ("stretchX", "stretchY")}
                     | {"content": [v * k for v in SHIELD["content"]]})
    out["arrow"] = (arrow(k), {})
    out["trees"] = (trees(k), {})
    out["waves"] = (waves(k), {})
    return out


def sheet(imgs, k, folder, name, width):
    """Lays the images {name: (image, index entry)} on one sheet: <folder>/<name>[@2x].png + .json."""
    x = y = row = 0
    place = {}
    for key, (im, extra) in imgs.items():
        if x + im.width > width:
            x, y, row = 0, y + row + 2 * k, 0
        place[key] = (x, y)
        x += im.width + 2 * k; row = max(row, im.height)
    sheet = Image.new("RGBA", (width, y + row), (0, 0, 0, 0))
    index = {}
    for key, (im, extra) in imgs.items():
        px, py = place[key]
        sheet.paste(im, (px, py))
        index[key] = {"x": px, "y": py, "width": im.width, "height": im.height, "pixelRatio": k, **extra}
    suffix = "" if k == 1 else "@%dx" % k
    sheet.save("%s/%s%s.png" % (folder, name, suffix), optimize=True)
    with open("%s/%s%s.json" % (folder, name, suffix), "w") as f:
        json.dump(index, f, indent=1, sort_keys=True)
        f.write("\n")


if __name__ == "__main__":
    for k in (1, 2):
        sheet(images(k), k, sys.argv[1], "game", width=256 * k)
