"""Packs a folder of PNGs into a set of map pictures the app can import (👤 Hình trên bản đồ -> Nhập từ tệp).

    pip install Pillow
    python3 tool/map/make_picture_pack.py --name "Kẹo ngọt" --pictures my-set --out keo-ngot.json

One PNG per picture, named after it, square and see-through around the drawing, 96 px or larger:

    cafe restaurant bar shop school health worship park transit hotel sight show money sport fuel office
    hospital home1 home2 home3 block

Any may be left out. A place without one keeps the app's round badge, a hospital looks like a clinic, houses without
home1 stay plain shapes, and home1 stands in for the other houses. The dot, name box, shield, arrow and patterns are
the app's own, unless the folder has them (label-box and shield can't be replaced: they stretch around their text).
"""
import argparse
import base64
import json
import sys
import tempfile
from pathlib import Path

from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
import game_sprite  # noqa: E402

PX = 32  # logical px on the map, as the app's own sets
EXTRA = ["hospital", "home1", "home2", "home3", "block"]
KEPT = {"label-box": 0, "shield": 0, "dot": 10, "arrow": 12, "trees": 32, "waves": 32}  # name: its size


def fit(path, px):
    """The picture in a px x px square, whole and in the middle."""
    im = Image.open(path).convert("RGBA")
    k = px / max(im.size)
    im = im.resize((max(1, round(im.width * k)), max(1, round(im.height * k))), Image.LANCZOS)
    out = Image.new("RGBA", (px, px), (0, 0, 0, 0))
    out.paste(im, ((px - im.width) // 2, (px - im.height) // 2))
    return out


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--name", required=True)
    ap.add_argument("--pictures", required=True, type=Path)
    ap.add_argument("--out", required=True)
    a = ap.parse_args()
    own = {p.stem: p for p in sorted(a.pictures.glob("*.png"))}
    known = {*game_sprite.images(1), *EXTRA} - {"label-box", "shield"}
    for name in sorted(set(own) - known):
        print(f"not a picture the map uses, left out: {name}.png")
    sprite = {}
    with tempfile.TemporaryDirectory() as tmp:
        for k, key in ((1, "1x"), (2, "2x")):
            sharp = 1 if k == 1 else 3  # as in picture_sets.py: sharper than 2x on today's phones
            images = {n: (im, {"pixelRatio": k, **extra}) for n, (im, extra) in game_sprite.images(k).items()}
            for name in game_sprite.BADGES:  # beside drawn pictures: 28 px, or they would come out small
                images[name] = (images[name][0], {"pixelRatio": round(k * 24 / 28, 4)})
            for name in set(own) & known:
                images[name] = (fit(own[name], KEPT.get(name, PX) * sharp), {"pixelRatio": sharp})
            game_sprite.sheet(dict(sorted(images.items())), k, tmp, "set", width=(PX * sharp + 2 * k) * 7)
            at = Path(tmp) / ("set" if k == 1 else "set@2x")
            sprite[key] = {"index": json.loads(Path(f"{at}.json").read_text()),
                           "png": base64.b64encode(Path(f"{at}.png").read_bytes()).decode()}
    with open(a.out, "w") as f:
        json.dump({"findmePictures": 1, "name": a.name, "sprite": sprite}, f, ensure_ascii=False, separators=(",", ":"))
    badges = sorted(set(game_sprite.BADGES) - set(own))
    print(f"{a.out}: {len(set(own) & known)} pictures" + (f"; round badges for {', '.join(badges)}" if badges else ""))


if __name__ == "__main__":
    main()
