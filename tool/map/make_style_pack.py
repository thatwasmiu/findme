"""Packs a MapLibre style made for Find Me's map into one style file the app can import (👤 Kiểu bản đồ).

    python3 tool/map/make_style_pack.py --name "Đêm" --style assets/map/style.json --out night.json \\
        [--sprite assets/map/sprite] [--widget widget.json] [--recolour colours.json]

--sprite adds game[@2x].png/.json from that folder (without it the pack uses the app's own badges, boxes and
patterns by name). --widget is a JSON object of the home screen widget's colours (earth, park, water, building,
shadow, ink, road, highway as #rrggbb). --recolour is a JSON object {"paint": {"#old": "#new"}, "text":
{"#old": "#new"}}: "text" applies to text-color and text-halo-color, "paint" to every other colour, so one file can
turn a light style dark. Only the layers are kept: the app always uses its own map, fonts and sprite address, and
refuses a style whose layers name another source, use 3D, have over 300 layers or hold any address.
"""
import argparse, base64, json

TEXT_KEYS = {"text-color", "text-halo-color"}


def recolour(value, mapping, key=None):
    table = mapping.get("text" if key in TEXT_KEYS else "paint", {})
    if isinstance(value, str):
        return table.get(value.lower(), value)
    if isinstance(value, list):
        return [recolour(v, mapping, key) for v in value]
    if isinstance(value, dict):
        return {k: recolour(v, mapping, k if k in TEXT_KEYS or key not in TEXT_KEYS else key) for k, v in value.items()}
    return value


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--name", required=True)
    ap.add_argument("--style", required=True)
    ap.add_argument("--out", required=True)
    ap.add_argument("--sprite")
    ap.add_argument("--widget")
    ap.add_argument("--recolour")
    a = ap.parse_args()
    style = json.load(open(a.style))
    layers = style["layers"]
    if a.recolour:
        mapping = json.load(open(a.recolour))
        mapping = {part: {k.lower(): v for k, v in table.items()} for part, table in mapping.items()}
        # Names in boxes (icon-text-fit) sit on the box's own colour, so their text follows "paint", not "text".
        layers = [dict(l, paint=recolour(l["paint"], {"paint": mapping.get("paint", {})}
                                         if "icon-text-fit" in l.get("layout", {}) else mapping))
                  if "paint" in l else l for l in layers]
    pack = {"findmeStyle": 1, "name": a.name, "style": {"version": 8, "layers": layers}}
    if a.sprite:
        pack["sprite"] = {
            key: {"index": json.load(open("%s/game%s.json" % (a.sprite, suffix))),
                  "png": base64.b64encode(open("%s/game%s.png" % (a.sprite, suffix), "rb").read()).decode()}
            for key, suffix in (("1x", ""), ("2x", "@2x"))
        }
    if a.widget:
        pack["widget"] = json.load(open(a.widget))
    with open(a.out, "w") as f:
        json.dump(pack, f, ensure_ascii=False, separators=(",", ":"))


if __name__ == "__main__":
    main()
