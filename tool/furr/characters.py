"""Draws the characters people can pick instead of Ferr: assets/images/characters/<name>.webp.

    pip install cairosvg Pillow
    python tool/furr/characters.py          # all of them
    python tool/furr/characters.py buffalo  # one

They live on Ferr's 390 x 390 square, with his outline, head and feet in the same place, so every spot in the app that
shows him (the map, the top bar, the bag, the home screen widget) can show them. Ferr himself stays on the app's icon
and the welcome screen. A new one: add it to CHARACTERS here and to Character in lib/features/looks/domain/looks.dart.
"""

import sys

from outfits import BODY, HEAD, INK, LINE, ROOT, SIZE, THIN, dots, svg
from PIL import Image

X, Y, RX, RY = HEAD


def head(fill, art=""):
    """Ferr's head shape in [fill], with [art] inside it and the outline on top."""
    e = f'<ellipse cx="{X}" cy="{Y}" rx="{RX - 4.5}" ry="{RY - 4.5}"'
    return (
        f'<defs><clipPath id="h">{e}/></clipPath></defs>'
        f'{e} fill="{fill}"/><g clip-path="url(#h)">{art}</g>{e} fill="none" {LINE}/>'
    )


def body(fill, art=""):
    return (
        f'<defs><clipPath id="b"><path d="{BODY}"/></clipPath></defs>'
        f'<g clip-path="url(#b)"><path d="{BODY}" fill="{fill}"/>{art}</g>'
        f'<path d="{BODY}" fill="none" {LINE}/>'
    )


def feet(fill):
    return "".join(
        f'<rect x="{x}" y="346" width="34" height="28" rx="12" fill="{fill}" {LINE}/>' for x in (141, 189)
    )


def eye(x, y, r=13, lid=0.0, look=0):
    """A round dark eye with two glints; [lid]: how much of it the eyelid covers (0 to 0.6)."""
    glints = dots([(x - 4 + look, y - 1)], 4.6, "#ffffff") + dots([(x + 5 + look, y + 5)], 2.3, "#ffffff")
    top = y - r + 2 * r * lid
    cut = f'<clipPath id="e{x}"><rect x="{x - 30}" y="{top}" width="60" height="60"/></clipPath>'
    line = (
        f'<path d="M{x - r - 6} {top + 1} H{x + r + 6}" stroke="{INK}" stroke-width="7" stroke-linecap="round"/>'
        if lid
        else ""
    )
    return f'<defs>{cut}</defs><g clip-path="url(#e{x})"><circle cx="{x}" cy="{y}" r="{r}" fill="{INK}"/>{glints}</g>{line}'


def cheeks(fill, y=224, dx=69):
    return dots([(X - dx, y), (X + dx, y)], 14, fill)


def mirror(art):
    """[art], and the same on the other side of the face."""
    return f'{art}<g transform="translate({2 * X} 0) scale(-1 1)">{art}</g>'


def line(d, width=6, colour=INK):
    return (
        f'<path d="{d}" fill="none" stroke="{colour}" stroke-width="{width}"'
        ' stroke-linecap="round" stroke-linejoin="round"/>'
    )


# --- the characters ------------------------------------------------------------------------------


def buffalo():
    """A water buffalo calf: slate grey, new horns, sleepy eyes, a rice stalk in its mouth."""
    skin, pale = "#8f9bb0", "#d9dee8"
    tail = (
        f'<path d="M236 330 C268 336 296 318 300 288" fill="none" stroke="{INK}" stroke-width="23" stroke-linecap="round"/>'
        f'<path d="M236 330 C268 336 296 318 300 288" fill="none" stroke="{skin}" stroke-width="8" stroke-linecap="round"/>'
        f'<path d="M300 296 C280 280 286 254 306 240 C322 256 326 282 300 296 Z" fill="{INK}" {LINE}/>'
    )
    horn = mirror(
        f'<path d="M112 122 C74 118 50 88 62 46 C74 70 96 84 138 88 Z" fill="#f3e3bf" {LINE}/>'
        + line("M80 92 C84 98 92 104 100 108", 5, "#cfb887")
    )
    ear = mirror(
        f'<path d="M82 144 C56 126 28 132 18 152 C36 176 62 180 84 168 Z" fill="{skin}" {LINE}/>'
        '<path d="M70 150 C56 143 42 146 34 153 C46 164 60 166 72 160 Z" fill="#e6a9b4"/>'
    )
    tuft = (
        f'<path d="M150 104 C146 82 158 70 170 76 C176 60 196 60 198 76 C212 72 220 86 212 104 C194 122 170 122 150 104 Z"'
        f' fill="{INK}"/>'
    )
    muzzle = (
        f'<ellipse cx="{X}" cy="238" rx="64" ry="40" fill="{pale}"/>'
        f'<ellipse cx="160" cy="224" rx="6.5" ry="8" fill="{INK}"/><ellipse cx="204" cy="224" rx="6.5" ry="8" fill="{INK}"/>'
    )
    face = (
        cheeks("#e6a9b4", 208, 76)
        + eye(134, 184, 16, 0.34)
        + eye(230, 184, 16, 0.34)
        + line("M120 156 L142 160", 7)
        + line("M222 160 L244 156", 7)
        + line("M160 246 Q182 260 206 245")
    )
    rice = (
        line("M204 246 C230 252 252 246 274 226", 5, "#7c9a3b")
        + "".join(
            f'<ellipse cx="{x}" cy="{y}" rx="8" ry="5" transform="rotate({a} {x} {y})" fill="#f5c84c" stroke="{INK}" stroke-width="3.5"/>'
            for x, y, a in ((262, 224, -70), (276, 236, 10), (272, 214, -80), (288, 224, -10), (286, 208, -50))
        )
    )
    return (
        tail
        + feet("#5f6a80")
        + body(skin, f'<ellipse cx="{X}" cy="326" rx="36" ry="30" fill="{pale}"/>')
        + horn
        + ear
        + head(skin, muzzle)
        + tuft
        + face
        + rice
    )


def duckling():
    """A yellow duckling: a tuft of down, a wide orange bill, a blue bandana, stubby wings."""
    down, dark, bill = "#ffd95e", "#f2ba35", "#ff9a3d"
    foot = "".join(
        f'<path d="M{x} 352 C{x - 22} 362 {x - 24} 378 {x - 14} 378 H{x + 14} C{x + 24} 378 {x + 22} 362 {x} 352 Z" fill="{bill}" {LINE}/>'
        for x in (154, 210)
    )
    tail = f'<path d="M230 330 C256 336 276 324 288 300 C294 326 284 352 236 354 Z" fill="{down}" {LINE}/>'
    wings = (
        f'<path d="M122 288 C98 290 80 304 74 324 C92 334 112 332 126 322 Z" fill="{dark}" {LINE}/>'
        f'<path d="M242 288 C266 280 284 264 290 246 C270 240 248 252 236 270 Z" fill="{dark}" {LINE}/>'
    )
    scarf = (
        f'<path d="M116 262 H248 L240 286 Q182 304 124 286 Z" fill="#4f86d6" {THIN}/>'
        f'<path d="M168 288 L186 328 L204 288 Z" fill="#4f86d6" {THIN}/>'
        + dots([(146, 278), (218, 278), (186, 302)], 4.5, "#ffffff")
    )
    tuft = (
        f'<path d="M160 100 C152 78 134 72 128 54 C150 54 164 62 172 74 C172 54 180 40 196 28 C200 48 198 62 194 74'
        f' C204 64 218 60 234 62 C226 78 212 84 206 102 Z" fill="{down}" {LINE}/>'
    )
    beak = (
        f'<path d="M160 236 Q182 270 206 236 Z" fill="#c9502f" {THIN}/>'
        f'<path d="M126 226 C138 212 158 206 168 198 Q182 190 196 198 C206 206 226 212 238 226 C224 244 206 236 182 242 C158 236 140 244 126 226 Z" fill="{bill}" {LINE}/>'
        + line("M172 210 V215", 5)
        + line("M192 210 V215", 5)
    )
    face = (
        cheeks("#ff9f8a", 214, 82)
        + eye(128, 178, 15)
        + eye(236, 178, 15)
        + line("M112 150 Q124 142 136 148", 6)
        + line("M228 148 Q240 142 252 150", 6)
    )
    return (
        tail
        + foot
        + wings
        + body(down, f'<ellipse cx="{X}" cy="336" rx="40" ry="28" fill="#fff0ae"/>')
        + tuft
        + head(down, f'<ellipse cx="{X}" cy="112" rx="70" ry="26" fill="#ffe894"/>')
        + scarf
        + face
        + beak
    )


def fox():
    """A red fox: tall ears, white cheeks, a big brush of a tail, one raised brow."""
    fur, dark, white = "#f08a3c", "#d96f24", "#fff6ea"
    tail = (
        f'<path d="M232 344 C290 356 346 318 342 246 C340 226 334 210 322 198 C314 226 292 232 280 256 C268 280 262 300 232 312 Z" fill="{fur}" {LINE}/>'
        f'<path d="M322 198 C334 210 340 226 342 246 C330 236 322 248 312 238 C306 246 298 240 290 243 C302 230 316 222 322 198 Z" fill="{white}" {THIN}/>'
        + line("M322 198 C334 210 340 226 342 246", 9)
    )
    ears = mirror(
        f'<path d="M72 160 C58 112 58 70 72 36 C106 48 138 76 154 110 Z" fill="{fur}" {LINE}/>'
        f'<path d="M86 124 C80 100 80 82 85 64 C104 74 120 90 130 106 Z" fill="{INK}"/>'
        '<path d="M96 122 C92 106 92 96 95 86 C106 94 114 102 120 110 Z" fill="#f7b7a3"/>'
    )
    cheek = mirror(
        f'<path d="M50 206 C84 196 120 200 150 226 C164 238 176 240 182 240 L182 300 L60 300 Z" fill="{white}"/>'
    )
    face = (
        cheeks("#ff9f8a", 222, 72)
        + eye(134, 186, 15, 0.3, 2)
        + eye(230, 186, 15, 0.3, 2)
        + line("M116 160 L146 164", 8)
        + line("M220 152 Q236 142 250 150", 8)
        + f'<path d="M168 214 Q182 206 196 214 Q192 230 182 232 Q172 230 168 214 Z" fill="{INK}"/>'
        + dots([(177, 215)], 3, "#ffffff")
        + line("M182 232 V240 Q198 254 214 240")
        + line("M182 240 Q172 248 162 242")
    )
    return (
        tail
        + feet(INK)
        + body(
            fur,
            f'<path d="M132 250 Q182 268 232 250 C236 290 214 332 182 340 C150 332 128 290 132 250 Z" fill="{white}"/>',
        )
        + ears
        + head(fur, cheek + line("M172 96 L176 122", 8, dark) + line("M192 96 L188 122", 8, dark))
        + face
    )


CHARACTERS = {"buffalo": buffalo, "duckling": duckling, "fox": fox}


def main():
    out = ROOT / "assets/images/characters"
    out.mkdir(parents=True, exist_ok=True)
    for name in sys.argv[1:] or CHARACTERS:
        picture = svg(CHARACTERS[name]()).resize((SIZE, SIZE), Image.LANCZOS)
        picture.save(out / f"{name}.webp", quality=88, method=6)
        print(name, (out / f"{name}.webp").stat().st_size // 1024, "KB", picture.getbbox())


if __name__ == "__main__":
    main()
