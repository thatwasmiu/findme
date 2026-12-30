"""Draws Ferr's outfits (assets/images/furr/<name>.webp) from his own picture, assets/images/furr_tiger.webp.

    pip install cairosvg Pillow
    python tool/furr/outfits.py            # all of them
    python tool/furr/outfits.py raincoat   # one

Each outfit is three small SVG drawings on Ferr's 390 x 390 square, stacked with his picture:

    back    behind him (a cape)
    (Ferr)
    body    his clothes, over his body
    (Ferr's head again, so a collar sits under his chin)
    front   what he wears on his head

The outlines use his own brown and width, so the clothes look drawn with him. The app shows the finished pictures: an
outfit costs the phone the same as plain Ferr. A new outfit: add it to OUTFITS here and to FurrOutfit in
lib/features/looks/domain/looks.dart.
"""

import io
import math
import sys
from pathlib import Path

import cairosvg
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
SIZE = 390
SCALE = 3  # drawn larger, then made smaller: smooth edges

INK = "#4a3530"  # Ferr's outline
LINE = f'stroke="{INK}" stroke-width="9" stroke-linejoin="round" stroke-linecap="round"'
THIN = f'stroke="{INK}" stroke-width="5" stroke-linejoin="round" stroke-linecap="round"'

# Ferr's head (outer edge of its outline) and body (middle of its outline), measured on his picture.
HEAD = (182, 185.5, 118.5, 94.5)
BODY = (
    "M127 262 C118 282 117 297 116.5 312 C116 336 126 352 148 361 C166 367 198 367 216 361"
    " C238 352 248 336 247.5 312 C247 297 246 282 237 262 Z"
)


def svg(inner: str) -> Image.Image:
    text = f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {SIZE} {SIZE}">{inner}</svg>'
    px = SIZE * SCALE
    png = cairosvg.svg2png(text.encode(), output_width=px, output_height=px)
    return Image.open(io.BytesIO(png)).convert("RGBA")


def on_body(fill: str, art: str) -> str:
    """Clothes that follow his body: [fill] and [art] inside it, his outline on top."""
    return (
        f'<defs><clipPath id="b"><path d="{BODY}"/></clipPath></defs>'
        f'<g clip-path="url(#b)"><path d="{BODY}" fill="{fill}"/>{art}</g>'
        f'<path d="{BODY}" fill="none" {LINE}/>'
    )


def dots(points, r, fill, extra=""):
    return "".join(f'<circle cx="{x}" cy="{y}" r="{r}" fill="{fill}" {extra}/>' for x, y in points)


def blossom(x, y, r, petal="#ffb3c7", heart="#f5b83d"):
    """A five-petal peach blossom."""
    at = [(x + r * math.sin(a), y - r * math.cos(a)) for a in (i * 2 * math.pi / 5 for i in range(5))]
    edge = f'stroke="{INK}" stroke-width="4"'
    return (
        dots([(round(px, 1), round(py, 1)) for px, py in at], r * 0.72, petal, edge)
        + dots([(round(px, 1), round(py, 1)) for px, py in at], r * 0.6, petal)
        + dots([(x, y)], r * 0.42, heart)
    )


# --- the outfits ---------------------------------------------------------------------------------


def non_la():
    """Conical leaf hat, blue shirt, chequered scarf."""
    checks = "".join(
        f'<rect x="{x}" y="{y}" width="9" height="9" fill="#3d3f5e"/>'
        for j, y in enumerate(range(262, 320, 9))
        for i, x in enumerate(range(100, 270, 9))
        if (i + j) % 2 == 0
    )
    scarf = "M112 262 L252 262 L243 290 Q182 312 121 290 Z"
    end = "M146 296 L176 300 L172 340 L142 334 Z"
    body = on_body(
        "#5b8bd0",
        f'<path d="M182 290 V370" stroke="#3f69a8" stroke-width="5"/>{dots([(195, 318), (195, 340)], 5, "#fff6df")}',
    ) + (
        f'<defs><clipPath id="s"><path d="{scarf}"/><path d="{end}"/></clipPath></defs>'
        f'<path d="{end}" fill="#fffdf6"/><path d="{scarf}" fill="#fffdf6"/><g clip-path="url(#s)">{checks}'
        "</g>"
        f'<path d="{end}" fill="none" {THIN}/><path d="{scarf}" fill="none" {THIN}/>'
    )
    cone = "M182 12 Q188 12 194 20 L312 122 Q318 130 306 134 Q182 160 58 134 Q46 130 52 122 L170 20 Q176 12 182 12 Z"
    rings = "".join(
        f'<path d="M{182 - w} {y} Q182 {y + w * 0.2:.0f} {182 + w} {y}" fill="none" stroke="#d3a95e" stroke-width="4"/>'
        for y, w in ((44, 40), (68, 68), (92, 96), (115, 124))
    )
    ribs = "".join(
        f'<path d="M182 14 L{x} 150" stroke="#e3c17f" stroke-width="3"/>' for x in (92, 137, 182, 227, 272)
    )
    front = (
        # the ribbon that holds it, along his cheeks
        '<path d="M78 138 C74 200 104 246 150 264" fill="none" stroke="#e4577f" stroke-width="9" stroke-linecap="round"/>'
        '<path d="M286 138 C290 200 260 246 214 264" fill="none" stroke="#e4577f" stroke-width="9" stroke-linecap="round"/>'
        f'<defs><clipPath id="c"><path d="{cone}"/></clipPath></defs>'
        f'<g clip-path="url(#c)"><path d="{cone}" fill="#f8e2b0"/>'
        f'<path d="M182 0 L340 150 L230 170 Z" fill="#eccb8c" opacity="0.8"/>{ribs}{rings}</g>'
        f'<path d="{cone}" fill="none" {LINE}/>'
    )
    return "", body, front


def raincoat():
    """Yellow raincoat with ears on the hood, red boots."""
    coat = "M128 262 C116 290 104 326 98 348 Q182 372 266 348 C260 326 248 290 236 262 Z"
    boots = (
        f'<path d="M136 346 V362 Q136 378 154 378 H168 Q176 378 176 368 V346 Z" fill="#e2574c" {LINE}/>'
        f'<path d="M228 346 V362 Q228 378 210 378 H196 Q188 378 188 368 V346 Z" fill="#e2574c" {LINE}/>'
    )
    body = (
        f'{boots}<path d="{coat}" fill="#ffd23f" {LINE}/>'
        '<path d="M182 282 V357" stroke="#d99a12" stroke-width="5"/>'
        f'{dots([(196, 304), (196, 328)], 6.5, "#1e3a6e")}'
        '<path d="M122 326 H150" stroke="#d99a12" stroke-width="6" stroke-linecap="round"/>'
        '<path d="M214 326 H242" stroke="#d99a12" stroke-width="6" stroke-linecap="round"/>'
    )
    hood = "M182 80 A129 105 0 1 1 181.9 80 Z"
    face = "M182 133 A95 69 0 1 0 182.1 133 Z"
    ears = "".join(
        f'<circle cx="{x}" cy="116" r="41" fill="#ffd23f" {LINE}/><circle cx="{x}" cy="118" r="21" fill="#f2b51d"/>'
        for x in (90, 274)
    )
    front = (
        f'{ears}<path d="{hood} {face}" fill="#ffd23f" fill-rule="evenodd" {LINE}/>'
        '<path d="M112 116 Q144 94 182 94" fill="none" stroke="#fff0a8" stroke-width="8" stroke-linecap="round"/>'
        # drawstrings
        '<path d="M164 276 V302 M200 276 V296" stroke="#fffdf6" stroke-width="6" stroke-linecap="round"/>'
    )
    return "", body, front


def rider():
    """Navy half helmet with goggles, brown jacket, red scarf in the wind."""
    back = f'<path d="M132 276 C96 268 84 292 46 280 C54 296 50 304 40 314 C78 324 104 312 136 300 Z" fill="#e2574c" {LINE}/>'
    body = on_body(
        "#a8703f",
        '<path d="M182 280 V370" stroke="#5f3b20" stroke-width="5"/>'
        '<path d="M182 292 L150 270 M182 292 L214 270" stroke="#5f3b20" stroke-width="6"/>'
        '<path d="M134 332 H160 M204 332 H230" stroke="#5f3b20" stroke-width="6" stroke-linecap="round"/>',
    ) + f'<path d="M116 262 H248 L240 288 Q182 308 124 288 Z" fill="#e2574c" {THIN}/>'
    shell = "M58 142 C58 62 118 34 182 34 C246 34 306 62 306 146 Q182 122 58 146 Z"
    front = (
        '<path d="M80 146 C76 204 106 246 152 264" fill="none" stroke="#a8703f" stroke-width="8" stroke-linecap="round"/>'
        '<path d="M284 146 C288 204 258 246 212 264" fill="none" stroke="#a8703f" stroke-width="8" stroke-linecap="round"/>'
        f'<defs><clipPath id="h"><path d="{shell}"/></clipPath></defs>'
        f'<g clip-path="url(#h)"><path d="{shell}" fill="#24478a"/>'
        '<path d="M164 20 H200 V130 H164 Z" fill="#f5b83d"/>'
        '<path d="M84 92 Q104 58 138 50" fill="none" stroke="#6f95d8" stroke-width="9" stroke-linecap="round"/></g>'
        f'<path d="{shell}" fill="none" {LINE}/>'
        # goggles pushed up on the helmet
        '<path d="M60 124 Q182 78 304 124" fill="none" stroke="#3a2a26" stroke-width="13"/>'
        f'<path d="M108 92 Q142 74 176 82 Q182 88 178 108 Q170 124 146 124 Q112 126 106 112 Q102 100 108 92 Z" fill="#bfeaf5" {LINE}/>'
        f'<path d="M256 92 Q222 74 188 82 Q182 88 186 108 Q194 124 218 124 Q252 126 258 112 Q262 100 256 92 Z" fill="#bfeaf5" {LINE}/>'
        '<path d="M122 106 L142 90 M206 106 L226 90" stroke="#ffffff" stroke-width="7" stroke-linecap="round"/>'
    )
    return back, body, front


def king():
    """Gold crown, navy cape with a white collar."""
    back = (
        f'<path d="M130 262 C96 290 74 330 58 368 Q182 392 306 368 C290 330 268 290 234 262 Z" fill="#24478a" {LINE}/>'
        '<path d="M72 352 Q182 374 292 352" fill="none" stroke="#f5b83d" stroke-width="7"/>'
    )
    collar = "M108 270 Q104 296 126 298 Q138 312 156 302 Q168 314 182 304 Q196 314 208 302 Q226 312 238 298 Q260 296 256 270 Z"
    spots = "".join(
        f'<path d="M{x} {y} v9" stroke="{INK}" stroke-width="5" stroke-linecap="round"/>'
        for x, y in ((128, 280), (152, 288), (212, 288), (236, 280))
    )
    body = (
        f'<path d="{collar}" fill="#fffdf6" {THIN}/>{spots}'
        f'<circle cx="182" cy="308" r="13" fill="#f5b83d" {THIN}/><circle cx="182" cy="308" r="5" fill="#e2574c"/>'
    )
    crown = "M116 106 L104 38 L146 68 L182 16 L218 68 L260 38 L248 106 Q182 82 116 106 Z"
    front = (
        f'<path d="{crown}" fill="#f8c445" {LINE}/>'
        '<path d="M120 96 Q182 72 244 96" fill="none" stroke="#d18f16" stroke-width="7"/>'
        f'<circle cx="104" cy="38" r="9" fill="#fff0a8" {THIN}/><circle cx="260" cy="38" r="9" fill="#fff0a8" {THIN}/>'
        f'<circle cx="182" cy="18" r="10" fill="#fff0a8" {THIN}/>'
        f'<path d="M182 50 L194 64 L182 78 L170 64 Z" fill="#e2574c" {THIN}/>'
        f'{dots([(142, 80), (222, 80)], 7, "#7cc7e8", THIN)}'
    )
    return back, body, front


def tet():
    """Red ao dai with gold, a rolled headdress and a peach blossom."""
    gown = "M128 262 C116 290 107 322 103 350 Q182 372 261 350 C257 322 248 290 236 262 Z"
    trousers = "".join(
        f'<path d="M{x} 340 V366 Q{x} 378 {x + 10} 378 H{x + 30} Q{x + 40} 378 {x + 40} 366 V340 Z" fill="#fffdf6" {LINE}/>'
        for x in (138, 186)
    )
    body = (
        f'{trousers}<path d="{gown}" fill="#d8362f" {LINE}/>'
        '<path d="M113 337 Q182 356 251 337" fill="none" stroke="#f5b83d" stroke-width="6"/>'
        # the slanted closing, from the collar to under his arm
        '<path d="M184 292 Q204 304 234 298" fill="none" stroke="#a81f1b" stroke-width="5" stroke-linecap="round"/>'
        f'{dots([(200, 300), (221, 301)], 5, "#f5b83d")}'
        f'{blossom(146, 318, 10, "#f5b83d", "#d8362f")}{blossom(214, 324, 10, "#f5b83d", "#d8362f")}'
        f'<path d="M138 262 H226 L220 288 Q182 298 144 288 Z" fill="#b3231f" {THIN}/>'
        '<path d="M150 283 Q182 291 214 283" fill="none" stroke="#f5b83d" stroke-width="4"/>'
    )
    ring = "M84 124 C78 74 126 48 182 48 C238 48 286 74 280 124 Q182 78 84 124 Z"
    folds = "".join(
        f'<path d="M{84 + i * 5} {116 - i * 14} Q182 {70 - i * 11} {280 - i * 5} {116 - i * 14}" fill="none"'
        ' stroke="#f5b83d" stroke-width="5"/>'
        for i in range(3)
    )
    front = (
        f'<defs><clipPath id="r"><path d="{ring}"/></clipPath></defs>'
        f'<path d="{ring}" fill="#c32a26"/><g clip-path="url(#r)">{folds}</g>'
        f'<path d="{ring}" fill="none" {LINE}/>'
        f'<path d="M262 82 Q288 66 296 44" fill="none" stroke="#7a4b2a" stroke-width="8" stroke-linecap="round"/>'
        f'{blossom(258, 86, 17)}{blossom(296, 46, 11)}'
    )
    return "", body, front


OUTFITS = {"non_la": non_la, "raincoat": raincoat, "rider": rider, "king": king, "tet": tet}


def dress(name: str) -> Image.Image:
    px = SIZE * SCALE
    furr = Image.open(ROOT / "assets/images/furr_tiger.webp").convert("RGBA").resize((px, px), Image.LANCZOS)
    x, y, rx, ry = HEAD
    mask = svg(f'<ellipse cx="{x}" cy="{y}" rx="{rx}" ry="{ry}" fill="#fff"/>').getchannel("A")
    head = Image.new("RGBA", furr.size)
    head.paste(furr, mask=mask)
    back, body, front = OUTFITS[name]()
    out = svg(back)
    for layer in (furr, svg(body), head, svg(front)):
        out.alpha_composite(layer)
    return out.resize((SIZE, SIZE), Image.LANCZOS)


if __name__ == "__main__":
    folder = ROOT / "assets/images/furr"
    folder.mkdir(parents=True, exist_ok=True)
    for name in sys.argv[1:] or OUTFITS:
        path = folder / f"{name}.webp"
        dress(name).save(path, quality=90, method=6)
        print(f"{path.relative_to(ROOT)}  {path.stat().st_size // 1024} KB")
