"""Draws the sets of map pictures people pick in 👤 Hình trên bản đồ: assets/map/sprite/<set>[@2x].png + .json, and
what the picker shows of each, assets/images/map_pictures/<set>.webp.

    pip install cairosvg Pillow
    python3 tool/map/picture_sets.py assets/map/sprite          # every set
    python3 tool/map/picture_sets.py assets/map/sprite old      # one
    python3 tool/map/picture_sets.py --png my-set old           # a set's pictures as PNGs, to start your own from

A set is a whole sprite, so the map swaps one address: little buildings under the same names as the round badges of
game_sprite.py (cafe, school, ...), a few more that only sets have (hospital, home1 to home3, block; map_pictures.dart
asks for them), and the name box, shield, arrow, dot and patterns of the app's own sprite as they are.

Everything is drawn here, in a 96 x 96 box with the ground at y = 86: 32 px on the map, at three pixels each in the
@2x sheet, so a picture is sharp on today's phones. A new set: a Look below, its name in MapPictures
(lib/features/looks/domain/looks.dart) and in both Strings.
"""
import io
import json
import sys
from dataclasses import dataclass
from pathlib import Path

import cairosvg
from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
import game_sprite  # noqa: E402

INK = "#3d3f5e"  # the map's own outline
WHITE = "#ffffff"
BOX = 96  # drawing units
PX = 32  # logical px on the map
GROUND = 86
CORAL, GOLD, GLASS, GREEN = "#ff8a73", "#ffd45e", "#bfe9f2", "#6fbf68"


# --- small SVG helpers --------------------------------------------------------------------------------------------
def n(v):
    return f"{v:.1f}".rstrip("0").rstrip(".")


def style(fill, w):
    line = f'stroke="{INK}" stroke-width="{w}" stroke-linejoin="round" stroke-linecap="round"' if w else ""
    return f'fill="{fill}" {line}'


def poly(pts, fill, w=5):
    return f'<polygon points="{" ".join(f"{n(x)},{n(y)}" for x, y in pts)}" {style(fill, w)}/>'


def path(d, fill="none", w=5):
    return f'<path d="{d}" {style(fill, w)}/>'


def rect(x0, y0, x1, y1, fill, w=5, r=0):
    return f'<rect x="{n(x0)}" y="{n(y0)}" width="{n(x1 - x0)}" height="{n(y1 - y0)}" rx="{r}" {style(fill, w)}/>'


def disc(x, y, r, fill, w=5):
    return f'<circle cx="{n(x)}" cy="{n(y)}" r="{n(r)}" {style(fill, w)}/>'


def line(pts, colour=INK, w=4):
    at = " ".join(f"{n(x)},{n(y)}" for x, y in pts)
    return (f'<polyline points="{at}" fill="none" stroke="{colour}" stroke-width="{w}" stroke-linejoin="round" '
            'stroke-linecap="round"/>')


def cross(x, y, r, colour):
    k = r * 0.36
    return rect(x - k, y - r, x + k, y + r, colour, 0, 1) + rect(x - r, y - k, x + r, y + k, colour, 0, 1)


def star(x, y, r, fill, w=3):
    from math import cos, pi, sin
    pts = [(x + (r if i % 2 == 0 else r * 0.45) * sin(i * pi / 5), y - (r if i % 2 == 0 else r * 0.45) * cos(i * pi / 5))
           for i in range(10)]
    return poly(pts, fill, w)


def paw(x, y, r, colour):
    toes = "".join(disc(x + dx * r, y + dy * r, r * 0.3, colour, 0) for dx, dy in ((-0.8, -0.3), (-0.3, -0.85),
                                                                                  (0.3, -0.85), (0.8, -0.3)))
    return toes + f'<ellipse cx="{n(x)}" cy="{n(y + r * 0.35)}" rx="{n(r * 0.62)}" ry="{n(r * 0.5)}" fill="{colour}"/>'


# --- the three looks ----------------------------------------------------------------------------------------------
@dataclass
class Look:
    roof: str  # which roof: gable, eaves or ears
    roofs: list  # roof colours
    walls: list  # wall colours
    door: str
    trim: str  # shutters, frames
    awning: tuple
    glass: str = GLASS
    leaves: tuple = (GREEN, "#a5dd96")


def roof(look, x0, x1, y, h, i=0):
    """A roof standing on a wall from x0 to x1 whose top is at y."""
    c = look.roofs[i % len(look.roofs)]
    m = (x0 + x1) / 2
    if look.roof == "gable":
        inset = min(h * 0.75, (x1 - x0) / 2 - 3)
        return poly([(x0 - 6, y), (x0 - 4 + inset, y - h), (x1 + 4 - inset, y - h), (x1 + 6, y)], c)
    if look.roof == "eaves":  # tiles, a short ridge and eaves that turn up
        top = max((x1 - x0) * 0.2, 5)
        d = (f"M{n(x0 - 9)} {n(y - 5)} Q{n(m - top - 4)} {n(y - 3)} {n(m - top)} {n(y - h)} L{n(m + top)} {n(y - h)} "
             f"Q{n(m + top + 4)} {n(y - 3)} {n(x1 + 9)} {n(y - 5)} Q{n(x1 + 5)} {n(y + 3)} {n(x1)} {n(y + 2)} "
             f"L{n(x0)} {n(y + 2)} Q{n(x0 - 5)} {n(y + 3)} {n(x0 - 9)} {n(y - 5)} Z")
        tiles = "".join(line([(x, y - 2), (x + (m - x) * 0.12, y - h * 0.38)], INK, 2)
                        for x in range(int(x0) + 5, int(x1) - 2, 9))
        return path(d, c) + f'<g opacity="0.45">{tiles}</g>' + line([(m - top - 1, y - h), (m + top + 1, y - h)], INK, 7)
    # ears: a round roof with a cat's ears
    w = x1 - x0 + 10
    e = min(w * 0.3, 20)
    a, b = x0 - 5, x1 + 5
    out = ""
    for x, s in ((a + 2, 1), (b - 2, -1)):
        out += poly([(x, y - h * 0.35), (x + s * e * 0.12, y - h - e * 0.55), (x + s * e, y - h * 0.8)], c)
        out += poly([(x + s * e * 0.24, y - h * 0.6), (x + s * e * 0.28, y - h - e * 0.12),
                     (x + s * e * 0.68, y - h * 0.8)], "#ffb3c7", 0)
    hump = f"M{n(a)} {n(y)} C{n(a)} {n(y - h * 1.15)} {n(a + w * 0.2)} {n(y - h)} {n(m)} {n(y - h)} " \
           f"C{n(b - w * 0.2)} {n(y - h)} {n(b)} {n(y - h * 1.15)} {n(b)} {n(y)} Z"
    return out + path(hump, c)


def window(look, x, y, w=11, h=12):
    if look.roof == "ears":
        return disc(x + w / 2, y + h / 2, w / 2 + 0.5, look.glass, 3.5)
    out = rect(x, y, x + w, y + h, look.glass, 3.5)
    if look.roof == "eaves":  # wooden shutters
        out += rect(x - 4, y, x, y + h, look.trim, 2.5) + rect(x + w, y, x + w + 4, y + h, look.trim, 2.5)
    return out


def door(look, m, w=13, h=20):
    if look.roof == "ears":
        r = w / 2
        return path(f"M{n(m - r)} {GROUND} V{n(GROUND - h + r)} A{n(r)} {n(r)} 0 0 1 {n(m + r)} {n(GROUND - h + r)} "
                    f"V{GROUND} Z", look.door, 4)
    out = rect(m - w / 2, GROUND - h, m + w / 2, GROUND, look.door, 4)
    if look.roof == "eaves":
        out += line([(m, GROUND - h), (m, GROUND)], INK, 2.5)
    return out


def awning(look, x0, x1, y, h=13, colours=None):
    a, b = colours or look.awning
    count = 5
    step = (x1 - x0) / count
    out = ""
    for i in range(count):
        l = x0 + i * step
        r = step / 2
        out += path(f"M{n(l)} {n(y)} H{n(l + step)} V{n(y + h - r)} A{n(r)} {n(r)} 0 0 1 {n(l)} {n(y + h - r)} Z",
                    a if i % 2 == 0 else b, 3)
    return out + line([(x0, y), (x1, y)], INK, 5)


def wall(look, x0, x1, y, i=0, colour=None):
    return rect(x0, y, x1, GROUND, colour or look.walls[i % len(look.walls)])


def shopfront(look, i, sign, colours=None):
    """A low shop: awning, door, window, and a big sign standing on its roof."""
    x0, x1, y = 16, 80, 52
    out = wall(look, x0, x1, y, i)
    if look.roof != "gable":
        out += roof(look, x0, x1, y, 15 if look.roof == "eaves" else 12, i)
    out += sign
    out += rect(23, 66, 47, 79, look.glass, 3.5) + door(look, 64, 15, 21)
    return out + awning(look, x0 - 4, x1 + 4, y + 1, 13, colours)


def flag(x, y, colour=CORAL):
    return line([(x, y + 22), (x, y)], INK, 4) + poly([(x, y), (x + 17, y + 5.5), (x, y + 11)], colour, 3.5)


# --- the pictures -------------------------------------------------------------------------------------------------
def eyes(*at):
    """A cat house looks at you: a slit in each round window."""
    return "".join(line([(x, y - 2.5), (x, y + 2.5)], INK, 3.5) for x, y in at)


def home1(k):
    if k.roof == "eaves":  # a tube house: narrow and tall
        return (wall(k, 30, 66, 36, 0) + roof(k, 30, 66, 36, 18, 0) + window(k, 42, 43, 12, 12)
                + rect(27, 60, 69, 65, k.trim, 3.5) + door(k, 48, 18, 19))
    if k.roof == "ears":
        return (wall(k, 20, 76, 50, 0) + roof(k, 20, 76, 54, 26, 0) + window(k, 27, 59) + window(k, 58, 59)
                + eyes((32.5, 65), (63.5, 65)) + door(k, 48, 13, 16))
    return (rect(62, 22, 71, 44, "#d9775f") + wall(k, 20, 76, 50, 0) + roof(k, 20, 76, 52, 26, 0) + door(k, 36, 14, 23)
            + window(k, 54, 60, 13, 12))


def home2(k):
    if k.roof == "eaves":
        return (wall(k, 18, 50, 46, 1) + roof(k, 18, 50, 46, 16, 1) + wall(k, 50, 80, 32, 2) + roof(k, 50, 80, 32, 15, 0)
                + window(k, 28, 52, 11, 10) + window(k, 60, 40, 11, 11) + door(k, 34, 14, 16) + door(k, 65, 14, 21))
    if k.roof == "ears":
        return (wall(k, 27, 69, 44, 1) + roof(k, 27, 69, 48, 24, 1) + window(k, 34, 53, 10, 10) + window(k, 52, 53, 10, 10)
                + eyes((39, 58), (57, 58)) + door(k, 48, 14, 17))
    return (wall(k, 27, 69, 42, 1) + roof(k, 27, 69, 44, 24, 1) + window(k, 34, 50, 10, 10) + window(k, 52, 50, 10, 10)
            + door(k, 48, 14, 20))


def home3(k):
    if k.roof == "eaves":
        return (wall(k, 20, 76, 54, 3) + roof(k, 20, 76, 54, 24, 1) + door(k, 48, 20, 22) + window(k, 27, 64, 7, 10)
                + window(k, 62, 64, 7, 10))
    if k.roof == "ears":
        return (wall(k, 16, 58, 52, 2) + wall(k, 58, 80, 62, 2) + rect(55, 58, 83, 66, k.roofs[0])
                + roof(k, 16, 58, 54, 24, 2) + door(k, 28, 13, 18) + window(k, 40, 60, 11, 11) + paw(70, 76, 6, INK))
    return (wall(k, 14, 52, 58, 2) + roof(k, 14, 52, 58, 18, 2) + wall(k, 50, 80, 44, 2) + roof(k, 50, 80, 45, 20, 2)
            + door(k, 65, 13, 20) + window(k, 22, 66, 18, 10) + window(k, 60, 51, 10, 9))


def block(k):
    """A tall building."""
    x0, x1 = (27, 69)
    out = wall(k, x0, x1, 24, 1)
    if k.roof == "gable":
        out += rect(23, 18, 73, 27, k.roofs[1]) + line([(58, 18), (58, 8)], INK, 4)
    else:
        out += roof(k, x0, x1, 26, 14, 1)
    for y in (32, 47):
        for x in (34, 52):
            out += window(k, x, y, 10, 10)
    return out + door(k, 48, 16, 20)


def hospital(k):
    """Wide wings, a taller middle, and the cross on a disc above the door."""
    out = wall(k, 8, 88, 52, colour=WHITE)
    out += rect(4, 47, 92, 56, k.roofs[0])
    out += wall(k, 29, 67, 34, colour=WHITE)
    if k.roof == "gable":
        out += rect(25, 28, 71, 37, k.roofs[0])
    else:
        out += roof(k, 29, 67, 36, 16, 0)
    out += disc(48, 50, 13, CORAL, 4) + cross(48, 50, 8, WHITE)
    for x in (13, 73):
        out += window(k, x, 64, 11, 11)
    return out + rect(39, 69, 57, GROUND, k.glass, 4) + line([(48, 69), (48, GROUND)], INK, 3)


def health(k):
    """Clinic or pharmacy: a small shop with a green cross."""
    sign = rect(30, 14, 66, 50, WHITE, 5, 6) + cross(48, 31, 13, "#4fb286")
    return shopfront(k, 0, sign, ("#7fd6a5", WHITE))


def cup(k):
    return (path("M31 20 H61 V34 Q61 46 51 46 H41 Q31 46 31 34 Z", WHITE) + path("M61 24 Q73 24 72 32 Q70 39 60 38")
            + line([(41, 14), (43, 8)], INK, 3.5) + line([(51, 14), (53, 8)], INK, 3.5)
            + path("M37 26 H55 V31 Q46 35 37 31 Z", "#a9714b", 0))


def cafe(k):
    return shopfront(k, 1, cup(k))


def restaurant(k):  # a bowl of noodles with chopsticks
    sign = (line([(52, 26), (72, 5)], INK, 4) + line([(60, 26), (79, 11)], INK, 4)
            + path("M27 27 Q32 17 40 22 Q48 14 56 22 Q64 17 69 27 Z", "#ffe9a8", 4)
            + path("M22 27 H74 Q72 47 57 49 H39 Q24 47 22 27 Z", CORAL))
    return shopfront(k, 2, sign)


def bar(k):
    sign = (poly([(29, 12), (67, 12), (48, 33)], "#ff8ac1") + line([(48, 33), (48, 48)], INK, 5)
            + line([(58, 14), (68, 3)], INK, 3.5) + disc(42, 18, 4, GOLD, 2.5))
    return shopfront(k, 3, sign, ("#c9a7ff", WHITE))


def shop(k):  # a basket of goods
    sign = (path("M34 26 Q34 9 48 9 Q62 9 62 26") + disc(41, 25, 7, CORAL, 3.5) + disc(55, 25, 7, "#a5dd96", 3.5)
            + poly([(27, 28), (69, 28), (64, 48), (32, 48)], GOLD) + line([(41, 34), (42, 43)], INK, 3)
            + line([(55, 34), (54, 43)], INK, 3))
    return shopfront(k, 1, sign, (CORAL, WHITE))


def school(k):
    out = wall(k, 9, 87, 56, colour="#ffe08a") + rect(5, 51, 91, 59, k.roofs[0])
    out += flag(48, 4) + wall(k, 31, 65, 42, colour="#ffe08a") + roof(k, 31, 65, 42, 18, 0)
    out += disc(48, 54, 8.5, WHITE, 4) + line([(48, 49), (48, 54), (52, 55)], INK, 3)
    for x in (14, 71):
        out += window(k, x, 66, 11, 10)
    return out + door(k, 48, 16, 18)


def worship(k):
    """A temple hall: two roofs, one above the other, whatever the set (a gable would read as a house)."""
    if k.roof == "ears":
        out = wall(k, 30, 66, 34, colour="#ffd9a0") + roof(k, 30, 66, 36, 18, 0)
        out += wall(k, 18, 78, 60, colour="#ffd9a0") + roof(k, 18, 78, 60, 16, 0)
    else:
        e = Look("eaves", ["#d9604a"], k.walls, k.door, k.trim, k.awning)
        out = wall(k, 32, 64, 36, colour="#ffd9a0") + roof(e, 32, 64, 36, 20)
        out += wall(k, 18, 78, 60, colour="#ffd9a0") + roof(e, 18, 78, 60, 17)
    out += rect(40, 68, 56, GROUND, "#8a4a3c", 4)
    for x in (27, 69):
        out += line([(x, 66), (x, GROUND)], "#d9604a", 6)
    return out + disc(48, 45, 4.5, GOLD, 3)


def tree(x, y, r, k, trunk=20):
    a, b = k.leaves
    out = rect(x - 4, y, x + 4, GROUND, "#a9714b", 4)
    if k.roof == "ears":  # clipped into a cat's head
        for s in (-1, 1):
            out += poly([(x + s * r * 0.95, y - r * 0.1), (x + s * r * 0.85, y - r * 1.35), (x + s * r * 0.15, y - r * 0.9)], a)
    out += disc(x, y, r, a)
    return out + disc(x - r * 0.35, y - r * 0.35, r * 0.28, b, 0)


def park(k):
    flowers = "".join(disc(x, 82, 4.5, c, 3) for x, c in ((44, "#ff9eb5"), (80, GOLD), (12, WHITE)))
    return tree(61, 38, 24, k) + tree(27, 54, 15, k) + flowers


def transit(k):
    """A tram from the front, on its rails."""
    c, top = k.awning[0], k.roofs[1]
    return (line([(22, 88), (32, 74)], INK, 5) + line([(74, 88), (64, 74)], INK, 5) + line([(40, 12), (48, 6), (56, 12)], INK, 4)
            + rect(21, 13, 75, 78, c, 5, 12) + path("M21 30 V25 Q21 13 33 13 H63 Q75 13 75 25 V30 Z", top)
            + rect(29, 32, 67, 52, k.glass, 4, 4) + line([(48, 32), (48, 52)], INK, 3.5)
            + disc(32, 65, 5, GOLD, 3.5) + disc(64, 65, 5, GOLD, 3.5) + line([(43, 66), (53, 66)], INK, 4)
            + rect(38, 18, 58, 25, WHITE, 3, 2))


def hotel(k):
    out = wall(k, 20, 66, 30, 2)
    if k.roof == "gable":
        out += rect(16, 24, 70, 33, k.roofs[2 % len(k.roofs)])
    else:
        out += roof(k, 20, 66, 32, 15, 2)
    for y in (39, 54):
        for x in (27, 47):
            out += window(k, x, y, 10, 9)
    out += door(k, 42, 15, 17)
    bed = (rect(60, 44, 92, 70, "#8f7be0", 5, 4) + line([(66, 50), (66, 64)], WHITE, 4) + line([(66, 60), (86, 60), (86, 64)], WHITE, 4)
           + rect(70, 53, 78, 58, WHITE, 0, 2))
    return out + bed


def sight(k):
    """A stone tower with a star flag."""
    out = line([(48, 26), (48, 5)], INK, 4) + poly([(48, 5), (68, 10), (48, 17)], GOLD, 3.5)
    if k.roof == "gable":
        for x in (31, 43, 55):
            out += rect(x, 22, x + 10, 34, "#d8d2e8", 4)
        out += poly([(31, 32), (65, 32), (69, 86), (27, 86)], "#d8d2e8")
    else:
        out += wall(k, 34, 62, 32, colour="#d8d2e8") + wall(k, 26, 70, 58, colour="#d8d2e8")
        out += roof(k, 34, 62, 34, 13, 0) + roof(k, 26, 70, 59, 13, 0)
    out += line([(36, 75), (42, 75)], INK, 2.5) + line([(56, 68), (62, 68)], INK, 2.5)
    out += star(48, 47, 8, GOLD, 3)
    return out + path("M41 86 V75 A7 7 0 0 1 55 75 V86 Z", INK, 0)


def show(k):
    """A theatre: closed curtains under a gold fringe, a star over the stage."""
    out = wall(k, 14, 82, 44, colour="#fff3dc")
    out += roof(k, 14, 82, 44, 20, 0) if k.roof != "gable" else path("M10 46 Q48 8 86 46 Z", k.roofs[0])
    out += rect(23, 52, 73, GROUND, "#e2575f", 4)
    for x in (33, 41, 55, 63):
        out += line([(x, 62), (x, 82)], "#a83a48", 3)
    out += line([(48, 60), (48, 84)], INK, 3)
    out += path("M23 52 H73 V59 Q67 66 61 59 Q54 66 48 59 Q42 66 35 59 Q29 66 23 59 Z", GOLD, 3.5)
    return out + star(48, 32, 14, GOLD, 4)


def columns(k, i, crest):
    out = wall(k, 16, 80, 48, colour="#fff3dc")
    out += poly([(8, 48), (48, 18), (88, 48)], k.roofs[i % len(k.roofs)]) if k.roof == "gable" else roof(k, 16, 80, 48, 26, i)
    for x in (24, 40, 56, 72):
        out += line([(x, 55), (x, 78)], INK, 9) + line([(x, 55), (x, 78)], WHITE, 4)
    return out + rect(10, 79, 86, GROUND + 1, "#e9dcc4", 4) + crest


def money(k):
    coin = disc(48, 37, 13, GOLD, 4) + rect(43.5, 32.5, 52.5, 41.5, WHITE, 3)  # an old coin, square hole
    return columns(k, 1, coin)


def office(k):
    out = wall(k, 14, 82, 46, colour="#dfe5ff") + flag(48, 18 if k.roof == "gable" else 8, GOLD)
    out += rect(10, 41, 86, 50, "#7f93e8") if k.roof == "gable" else roof(k, 14, 82, 48, 18, 2)
    for x in (21, 64):
        out += window(k, x, 57, 11, 11)
    return out + door(k, 48, 18, 26) + line([(36, 86), (60, 86)], INK, 6)


def sport(k):
    """A stadium bowl with a ball."""
    out = flag(16, 22, CORAL) + flag(66, 22, GOLD)
    out += path("M8 50 Q48 34 88 50 L82 86 H14 Z", k.walls[0]) + path("M8 50 Q48 34 88 50 Q48 66 8 50 Z", "#8fd18a")
    for x in (24, 72):
        out += path(f"M{x - 5} 86 V74 A5 5 0 0 1 {x + 5} 74 V86 Z", INK, 0)
    ball = disc(48, 68, 15, WHITE, 4.5)
    if k.roof == "ears":
        return out + ball + paw(48, 68, 8, INK)
    return out + ball + poly([(48, 61), (54.5, 66), (52, 73.5), (44, 73.5), (41.5, 66)], INK, 0)


def fuel(k):
    out = rect(22, 24, 60, 80, k.awning[0], 5, 5) + rect(29, 31, 53, 47, k.glass, 4, 2)
    out += path("M60 38 H66 Q71 38 71 44 V66 Q71 72 76 72 Q81 72 81 66 V40 L73 31")
    out += path("M41 52 Q50 62 47 68 Q41 74 35 68 Q32 62 41 52 Z", WHITE, 3.5) + rect(15, 78, 67, GROUND + 1, INK, 0, 3)
    return out + roof(k, 22, 60, 26, 13, 0)


PICTURES = {f.__name__: f for f in (
    cafe, restaurant, bar, shop, school, health, worship, park, transit, hotel, sight, show, money, sport, fuel, office,
    hospital, home1, home2, home3, block)}

LOOKS = {
    # Pastel walls under coral, blue and yellow roofs.
    "town": Look("gable", [CORAL, "#7fb2e8", "#f2b84b"], ["#fff3dc", "#dff0ff", "#ffe1e6", "#e6f6df"], "#a9714b", WHITE,
                 (CORAL, WHITE)),
    # Ochre walls, green shutters, tiled roofs with eaves that turn up.
    "old": Look("eaves", ["#c9664a", "#a8604c"], ["#ffcf6b", "#ffe2a0", "#f7b95c", "#ffd98c"], "#8a4f35", "#4f9c83",
                ("#d9604a", "#ffe9b8"), "#8fc9c4", ("#5aa860", "#97cf86")),
    # Round roofs with ears.
    "cats": Look("ears", ["#b9a3f0", "#ff9eb5", "#7fcfc0"], ["#fff6ea", "#ffeef2", "#eef0ff", "#eafaf4"], "#8c6fd1", WHITE,
                 ("#ff9eb5", WHITE), "#ffe28a", ("#7cc98a", "#b7ebb9")),
}


def picture(look, name, px):
    """One picture px pixels wide: the drawing over its own hard shadow, down and to the right like the badges'."""
    k = 4
    svg = f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {BOX} {BOX}">{PICTURES[name](look)}</svg>'
    big = Image.open(io.BytesIO(cairosvg.svg2png(svg.encode(), output_width=px * k, output_height=px * k))).convert("RGBA")
    d = round(px * k * 4 / BOX)
    out = Image.new("RGBA", big.size, (0, 0, 0, 0))
    shade = Image.new("RGBA", big.size, tuple(int(INK[i:i + 2], 16) for i in (1, 3, 5)) + (0,))
    shade.putalpha(big.getchannel("A").point(lambda a: a * 90 // 255))
    out.paste(shade, (d, d))
    out.alpha_composite(big)
    return out.resize((px, px), Image.LANCZOS)


def pack(folder, name):
    for k in (1, 2):
        ratio = 1 if k == 1 else 3  # the pictures in the @2x sheet are sharper than 2x; every image names its own ratio
        images = {key: (picture(LOOKS[name], key, PX * ratio), {"pixelRatio": ratio}) for key in PICTURES}
        for key, (image, extra) in game_sprite.images(k).items():
            if key not in images:
                images[key] = (image, {"pixelRatio": k, **extra})
        game_sprite.sheet(images, k, folder, name, width=(PX * ratio + 2 * k) * 7)


def preview(folder, name):
    """What the picker shows: a corner of a map with the set on it. The badges get one too, with plain houses."""
    w, h, k = 324, 300, 2
    peach, shadow, land, road = "#ffd9b8", "#e3c9a3", "#fff1d6", WHITE
    plots = ((30, 26, 118, 104), (206, 30, 290, 108), (36, 196, 112, 272))
    lines = (((-20, 158), (344, 140)), ((160, -20), (176, 320)))
    svg = f'<rect width="{w}" height="{h}" fill="{land}"/><rect x="196" y="176" width="160" height="160" fill="#a8dd9c"/>'
    for x0, y0, x1, y1 in plots:
        svg += rect(x0 + 5, y0 + 6, x1 + 5, y1 + 6, shadow, 0) + rect(x0, y0, x1, y1, peach, 4)
    svg += "".join(line(at, INK, 36) for at in lines) + "".join(line(at, road, 28) for at in lines)
    svg = f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {w} {h}">{svg}</svg>'
    out = Image.open(io.BytesIO(cairosvg.svg2png(svg.encode(), output_width=w * k, output_height=h * k))).convert("RGBA")
    if name == "game":
        badges = game_sprite.images(8)
        at = (("health", 248, 66), ("cafe", 76, 232), ("park", 256, 236))
        images = [(badges[key][0].resize((78 * k, 78 * k), Image.LANCZOS), x, y) for key, x, y in at]
    else:
        at = (("home1", 72, 58, 100), ("hospital", 246, 62, 124), ("cafe", 74, 226, 112), ("park", 258, 232, 112))
        images = [(picture(LOOKS[name], key, size * k), x, y) for key, x, y, size in at]
    for image, x, y in images:
        out.alpha_composite(image, (x * k - image.width // 2, y * k - image.height // 2))
    out.convert("RGB").resize((w, h), Image.LANCZOS).save(f"{folder}/{name}.webp", quality=88, method=6)


if __name__ == "__main__":
    if sys.argv[1] == "--png":  # make_picture_pack.py turns the folder into a file the app can import
        out = Path(sys.argv[2])
        out.mkdir(parents=True, exist_ok=True)
        for key in PICTURES:
            picture(LOOKS[sys.argv[3]], key, 192).save(out / f"{key}.png")
        sys.exit()
    previews = Path(sys.argv[1]).parents[1] / "images/map_pictures"
    previews.mkdir(exist_ok=True)
    for each in sys.argv[2:] or ["game", *LOOKS]:
        if each != "game":  # the badges' own sprite is game_sprite.py's
            pack(sys.argv[1], each)
        preview(previews, each)
