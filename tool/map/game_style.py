"""Turns assets/map/style.json into the cute game-map look, in place: cream land, mint parks with little trees,
aqua water with ripples and an outlined shore, buildings with a navy outline and a hard shadow, white roads with
navy edges, coral highways, round place badges and slanted name boxes from the app's own sprite (game_sprite.py).

    python3 tool/map/game_style.py assets/map/style.json

Safe to run again: it rebuilds the extra layers it adds.
"""
import copy, json, sys

LAND = "#fff1d6"; PARK = "#a8dd9c"; WOOD = "#8fd18a"; WATER = "#9fdbe6"; SAND = "#ffe6a8"
BUILDING = "#ffd9b8"; SHADOW = "#e3c9a3"; INK = "#3d3f5e"; WHITE = "#ffffff"; HIGHWAY = "#ff8a73"
TUNNEL = "#f1e6d0"; WATER_TEXT = "#1f6f7d"; SOFT_INK = "#6e7090"
ADDED = {"landuse_park_trees", "water_waves", "water_shore", "buildings_shadow", "buildings_outline",
         "places_locality_dot"}

FILLS = {
    "earth": LAND, "landuse_park": PARK, "landuse_urban_green": "#bfe6b0", "landuse_hospital": "#ffdcdc",
    "landuse_industrial": "#eee1cc", "landuse_school": "#fff0b3", "landuse_beach": SAND, "landuse_zoo": "#b8e3a5",
    "landuse_aerodrome": "#e8e4f5", "landuse_runway": "#d9d2e8", "landuse_pedestrian": "#fbe7c6",
    "landuse_pier": "#e8d3b0", "water": WATER,
}
LANDCOVER = {"grassland": "#c9e8a8", "barren": "#f3e2c0", "urban_area": "#f8e6c8", "farmland": "#e6eeb0",
             "glacier": "#f4f7fb", "scrub": "#b9e0a0", "forest": WOOD}

# Protomaps place kinds -> the badge that stands for them (game_sprite.py BADGES); everything else gets "dot".
BADGE_KINDS = {
    "cafe": ["cafe", "bakery", "ice_cream", "confectionery", "tea"],
    "restaurant": ["restaurant", "fast_food", "food_court"],
    "bar": ["bar", "pub", "nightclub", "biergarten"],
    "shop": ["supermarket", "convenience", "clothes", "electronics", "books", "beauty", "marketplace", "mall",
             "department_store", "shop", "gift", "hardware", "mobile_phone", "florist", "jewelry", "shoes",
             "bicycle", "car", "optician", "hairdresser", "laundry", "variety_store", "toys", "furniture",
             "sports", "stationery", "chemist", "cosmetics"],
    "school": ["school", "university", "college", "kindergarten", "library"],
    "health": ["hospital", "clinic", "doctors", "dentist", "pharmacy", "veterinary"],
    "worship": ["place_of_worship", "shrine", "monument", "memorial"],
    "park": ["park", "garden", "playground", "nature_reserve", "forest", "zoo", "beach", "peak", "animal"],
    "transit": ["station", "train_station", "halt", "subway", "bus_stop", "bus_station", "ferry_terminal",
                "aerodrome", "marina"],
    "hotel": ["hotel", "hostel", "guest_house", "motel"],
    "sight": ["museum", "attraction", "artwork", "viewpoint", "castle", "gallery", "arts_centre", "ruins"],
    "show": ["theatre", "cinema"],
    "money": ["bank", "atm", "bureau_de_change"],
    "sport": ["stadium", "sports_centre", "pitch", "swimming_pool", "fitness_centre"],
    "fuel": ["fuel", "charging_station"],
    "office": ["townhall", "post_office", "police", "courthouse", "embassy", "fire_station"],
}


def badge_expr():
    expr = ["match", ["get", "kind"]]
    for badge, kinds in BADGE_KINDS.items():
        expr += [kinds, badge]
    return expr + ["dot"]


def casing_width(old):
    """A chunkier navy edge: same zoom it starts at, 1.6 px by street zoom, 2.6 px close up."""
    start = old[3] if isinstance(old, list) and old[:1] == ["interpolate"] else 12
    return ["interpolate", ["linear"], ["zoom"], start, 0, start + 0.5, 1, 15, 1.6, 18, 2.6]


def main(path):
    style = json.load(open(path))
    style["sprite"] = "{{SPRITE_URL}}"
    layers = [l for l in style["layers"] if l["id"] not in ADDED]
    out = []
    for l in layers:
        lid, kind, paint, layout = l["id"], l["type"], l.setdefault("paint", {}), l.setdefault("layout", {})
        if lid == "background":
            paint["background-color"] = LAND
        elif lid in FILLS:
            paint["fill-color"] = FILLS[lid]
            paint.pop("fill-outline-color", None)
        elif lid == "landcover":
            expr = ["match", ["get", "kind"]]
            for k, c in LANDCOVER.items():
                expr += [k, c]
            paint["fill-color"] = expr + [LAND]
        elif lid in ("roads_runway", "roads_taxiway"):
            paint["line-color"] = "#d9d2e8"
        elif lid in ("water_stream", "water_river"):
            paint["line-color"] = WATER
        elif lid == "buildings":
            paint.update({"fill-color": BUILDING, "fill-opacity": 1})
            paint.pop("fill-outline-color", None)
        elif kind == "line" and lid.startswith("roads_") and lid.endswith(("_casing", "_casing_late", "_casing_early")):
            paint["line-color"] = INK
            if "line-width" in paint:
                paint["line-width"] = casing_width(paint["line-width"])
        elif lid.startswith("roads_tunnels_"):
            paint["line-color"] = TUNNEL
        elif lid in ("roads_other", "roads_bridges_other", "roads_pier"):
            paint["line-color"] = INK
        elif lid in ("roads_highway", "roads_bridges_highway"):
            paint["line-color"] = HIGHWAY
        elif lid in ("roads_major", "roads_link", "roads_minor", "roads_bridges_major", "roads_bridges_link",
                     "roads_bridges_minor"):
            paint["line-color"] = WHITE
        elif lid == "roads_minor_service":
            paint["line-color"] = "#fdfaf2"
        elif lid == "roads_rail":
            paint.update({"line-color": INK, "line-opacity": 0.8})
        elif lid in ("boundaries", "boundaries_country"):
            paint["line-color"] = "#9a7fc7"
        elif kind == "symbol":
            if "text-color" in paint or lid == "pois":
                water = lid.startswith("water_")
                paint.update({"text-color": WATER_TEXT if water else (SOFT_INK if lid == "address_label" else INK),
                              "text-halo-color": WHITE, "text-halo-width": 1.5})
            if lid in ("roads_labels_minor", "roads_labels_major"):
                layout["text-font"] = ["Noto Sans Medium"]
            if lid == "pois":
                layout.update({"icon-image": badge_expr(), "icon-size": 0.9, "text-font": ["Noto Sans Medium"]})
            if lid == "roads_shields":
                layout.update({"icon-image": "shield", "icon-text-fit": "both",
                               "icon-text-fit-padding": [1, 3, 1, 3]})
                layout.pop("icon-size", None)
                paint.update({"text-color": INK, "text-halo-width": 0})
        out.append(l)

        # Extra layers right after the one they belong to.
        if lid == "landuse_park":
            trees = copy.deepcopy(l)
            trees["id"] = "landuse_park_trees"
            trees["minzoom"] = 13
            trees["filter"] = ["in", "kind", "national_park", "park", "nature_reserve", "forest", "wood", "garden",
                               "golf_course", "protected_area"]
            trees["paint"] = {"fill-pattern": "trees"}
            out.append(trees)
        if lid == "water":
            out.append({"id": "water_waves", "type": "fill", "source": "protomaps", "source-layer": "water",
                        "minzoom": 12, "filter": ["==", "$type", "Polygon"], "paint": {"fill-pattern": "waves"}})
            out.append({"id": "water_shore", "type": "line", "source": "protomaps", "source-layer": "water",
                        "minzoom": 11, "filter": ["==", "$type", "Polygon"],
                        "paint": {"line-color": INK, "line-width": ["interpolate", ["linear"], ["zoom"],
                                                                    11, 0.5, 15, 1.5, 18, 2.5]}})
        if lid == "buildings":
            shadow = copy.deepcopy(l)
            shadow["id"] = "buildings_shadow"
            shadow["paint"] = {"fill-color": SHADOW,
                               "fill-translate": ["interpolate", ["linear"], ["zoom"], 14, ["literal", [1, 1]],
                                                  17, ["literal", [3, 4]]]}
            out.insert(len(out) - 1, shadow)  # under the buildings
            outline = copy.deepcopy(l)
            outline["id"] = "buildings_outline"
            outline["type"] = "line"
            outline["paint"] = {"line-color": INK,
                                "line-width": ["interpolate", ["linear"], ["zoom"], 14, 0.3, 16, 1, 18, 1.8]}
            out.append(outline)

    # Name boxes: towns from zoom 8 and neighbourhoods. Below zoom 8 towns keep a small dot.
    final = []
    for l in out:
        if l["id"] == "places_locality":
            dot = copy.deepcopy(l)
            dot["id"] = "places_locality_dot"
            dot["maxzoom"] = 8
            dot["layout"]["icon-image"] = "dot"
            final.append(dot)
            l["minzoom"] = 8
            for key in ("text-variable-anchor", "text-radial-offset", "icon-size", "icon-padding"):
                l["layout"].pop(key, None)
        if l["id"] in ("places_locality", "places_subplace"):
            l["layout"].update({"icon-image": "label-box", "icon-text-fit": "both",
                                "icon-text-fit-padding": [2, 4, 3, 4], "text-anchor": "center",
                                "text-font": ["Noto Sans Medium"], "text-rotate": -2, "icon-rotate": -2})
            l["paint"].update({"text-halo-width": 0})
        final.append(l)
    style["layers"] = final
    with open(path, "w") as f:
        json.dump(style, f, ensure_ascii=False, separators=(",", ":"))


if __name__ == "__main__":
    main(sys.argv[1])
