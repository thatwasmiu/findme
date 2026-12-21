import gzip, sys, random
import mapbox_vector_tile as mvt
from pmtiles.writer import Writer
from pmtiles.tile import zxy_to_tileid, TileType, Compression

def tile_bytes(seed=0):
    E=4096
    layers=[
      {"name":"earth","features":[{"geometry":"POLYGON((0 0,4096 0,4096 4096,0 4096,0 0))","properties":{"kind":"earth"}}]},
      {"name":"water","features":[
        {"geometry":"POLYGON((0 0,1500 0,1500 1200,0 1200,0 0))","properties":{"kind":"lake"}},
        {"geometry":"LINESTRING(0 3000,4096 2600)","properties":{"kind":"river"}}]},
      {"name":"landuse","features":[{"geometry":"POLYGON((2500 2500,3800 2500,3800 3800,2500 3800,2500 2500),(2900 2900,3300 2900,3300 3300,2900 3300,2900 2900))","properties":{"kind":"park"}}]},
      {"name":"buildings","features":[{"geometry":"POLYGON((1800 1800,2200 1800,2200 2200,1800 2200,1800 1800))","properties":{"kind":"building","height":12.5}}]},
      {"name":"roads","features":[
        {"geometry":"LINESTRING(0 2048,4096 2048)","properties":{"kind":"major_road","name":"Đường Láng"}},
        {"geometry":"LINESTRING(2048 0,2048 4096)","properties":{"kind":"minor_road"}},
        {"geometry":"LINESTRING(0 500,4096 900)","properties":{"kind":"path","is_tunnel":True}},
        {"geometry":"LINESTRING(0 3500,4096 3500)","properties":{"kind":"rail","seed":seed}}]},
    ]
    return mvt.encode(layers, default_options={"y_coord_down": True, "quantize_bounds": None, "extents": E})

def write(path, extra=0):
    with open(path,"wb") as f:
        w=Writer(f)
        entries={}
        # the real tile: z14 over Hanoi (21.0285, 105.8542) -> x=13009, y=7213
        entries[zxy_to_tileid(14,13009,7213)] = tile_bytes()
        entries[zxy_to_tileid(14,13010,7213)] = tile_bytes(1)
        rnd=random.Random(1)
        for i in range(extra):
            z=14; x=rnd.randrange(12800,13300); y=rnd.randrange(7000,7500)
            entries.setdefault(zxy_to_tileid(z,x,y), b"x%d"%i)
        for tid in sorted(entries):
            w.write_tile(tid, gzip.compress(entries[tid]) if entries[tid][:1]!=b"x" else gzip.compress(entries[tid]))
        w.finalize({"tile_type":TileType.MVT,"tile_compression":Compression.GZIP,"min_zoom":14,"max_zoom":14,
                    "min_lon_e7":int(105.8*1e7),"min_lat_e7":int(21.0*1e7),"max_lon_e7":int(105.9*1e7),"max_lat_e7":int(21.1*1e7),
                    "center_zoom":14,"center_lon_e7":int(105.85*1e7),"center_lat_e7":int(21.03*1e7)},{"name":"test"})
write(sys.argv[1], int(sys.argv[2]) if len(sys.argv)>2 else 0)
