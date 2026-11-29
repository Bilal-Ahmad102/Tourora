"""Builds the Deosai terrain data around Sheosar Lake from real elevation and OpenStreetMap data.

Same sources, grids and file format as Assets/Babusar/tools/build_terrain.py, whose download,
sampling and mask helpers this reuses, so both maps load with Scripts/babusar/terrain.gd. The
differences: the map is centered on Sheosar Lake with Y = 0 at its water, the lake bed is cut
below a flat water line, the park road is gravel instead of asphalt, and there's no parking area
or shale. Downloads are cached in ~/.cache/tourora_deosai. Writes to Assets/Deosai/Data.

Run with: python3 build_terrain.py
"""

import json
import math
import os
import sys
import urllib.parse

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "..", "Babusar", "tools"))
import build_terrain as bt  # noqa: E402

LAT0, LON0 = 34.9909327, 75.2369775  # center of Sheosar Lake, OSM way 272810799
LAKE_ID = 272810799
bt.LAT0, bt.LON0 = LAT0, LON0
bt.MLON = math.cos(math.radians(LAT0)) * 111320.0
bt.CACHE = os.path.expanduser("~/.cache/tourora_deosai")
bt.OUT = os.path.join(HERE, "..", "Data")
RES = bt.RES
NEAR, MID, FAR, HORIZON = bt.NEAR_SPACING, bt.MID_SPACING, bt.FAR_SPACING, bt.HORIZON_SPACING
ROAD_FLAT = 3.5  # gravel road plus verges, fully flattened
ROAD_BLEND = 10.0
ROAD_GRAVEL = 2.5  # half width of the gravel


def load_osm():
    q = '[out:json][timeout:120];way(34.915,75.145,35.065,75.325);out geom tags;'
    path = bt.fetch(["https://overpass-api.de/api/interpreter", "https://overpass.kumi.systems/api/interpreter"],
                    f"{bt.CACHE}/osm.json", urllib.parse.urlencode({"data": q}).encode())
    feats = {"roads": [], "tracks": [], "water_lines": [], "lakes": [], "lake": None}
    for e in json.load(open(path))["elements"]:
        t = e.get("tags", {})
        if "geometry" not in e:
            continue
        pts = [bt.xz(p["lat"], p["lon"]) for p in e["geometry"]]
        hw = t.get("highway")
        if e["id"] == LAKE_ID:
            feats["lake"] = pts[:-1] if pts[0] == pts[-1] else pts
        elif hw in ("primary", "secondary", "tertiary", "unclassified"):
            feats["roads"].append(pts)
        elif hw in ("track", "path", "footway"):
            feats["tracks"].append(pts)
        elif t.get("waterway") in ("stream", "river"):
            feats["water_lines"].append((pts, 2.0 if t["waterway"] == "stream" else 6.0))
        elif t.get("natural") == "water" and pts[0] == pts[-1]:
            feats["lakes"].append(pts)
    return feats


def main():
    os.makedirs(f"{bt.CACHE}/dem", exist_ok=True)
    os.makedirs(bt.OUT, exist_ok=True)
    feats = load_osm()
    lake = feats["lake"]
    print("OSM: roads", len(feats["roads"]), "tracks", len(feats["tracks"]), "lakes", len(feats["lakes"]), "lake points", len(lake))
    m13 = bt.mosaic(13, 9500.0)
    m10 = bt.mosaic(10, 70000.0)

    # Road surface: the ground under each road, smoothed along it so it climbs evenly
    k = np.exp(-0.5 * (np.arange(-60, 61) / 20.0) ** 2)
    k /= k.sum()
    road_pts, road_hs = [], []
    for line in feats["roads"]:
        pts = bt.resample(line, 1.0)
        g = bt.sample_dem(m13, 13, pts[:, 0], pts[:, 1])
        road_pts.append(pts)
        road_hs.append(np.convolve(np.pad(g, 60, mode="edge"), k, mode="valid"))
    road = np.concatenate(road_pts)
    road_h = np.concatenate(road_hs)
    tracks = np.concatenate([bt.resample(t, 1.0) for t in feats["tracks"]])
    shore_line = bt.resample(lake + [lake[0]], 1.0)

    # Near: 2 m grid --------------------------------------------------------------
    X, Z = bt.grid(NEAR)
    ground = bt.sample_dem(m13, 13, X, Z)
    inside = bt.polygon_mask(lake, X, Z)
    # The source data's lake surface is noisy; the water line sits low in it
    base = float(np.percentile(ground[inside], 10))
    print("lake ground: p1", round(float(np.percentile(ground[inside], 1)), 1), "p10", round(base, 1),
          "p50", round(float(np.median(ground[inside])), 1), "p90", round(float(np.percentile(ground[inside], 90)), 1))
    shore_d = np.minimum(bt.stamp_distance(shore_line, NEAR, RES, 120.0), 120.0)
    road_d, road_avg, _ = bt.stamp_distance(road, NEAR, RES, ROAD_BLEND + 4, road_h)
    track_d = bt.stamp_distance(tracks, NEAR, RES, 12.0)
    # Gentle rolling detail; the plateau is smooth, so less than at Babusar
    detail = bt.fbm(X, Z, [(45.0, 0.8), (14.0, 0.3), (5.0, 0.1)], 3)
    H = ground + detail * bt.smoothstep(4.0, 25.0, np.minimum(road_d, shore_d))
    road_t = 1 - bt.smoothstep(ROAD_FLAT, ROAD_BLEND, road_d)
    H = H * (1 - road_t) + road_avg * road_t
    track_t = 1 - bt.smoothstep(1.5, 5.0, track_d)
    H = H * (1 - track_t * 0.6) + bt.blur(H, 2.0) * track_t * 0.6
    # Lake: the bed shelves down from the shore. The source data blurs the shore into a bank a
    # few meters high, so the last 50 m of ground eases down to just above the water.
    bank = base + 0.3 + shore_d * 0.02
    land = bank + (np.maximum(H, bank) - bank) * bt.smoothstep(0.0, 50.0, shore_d)
    bed = base - np.clip(0.4 + shore_d * 0.08, 0.4, 8.0)
    # Near the shore, one continuous beach slope through the water line instead of the bank and bed
    # meeting in a 0.7 m step on the OSM outline, which drew the waterline as that outline's
    # straight segments and corners, stair-stepped by the 2 m grid. Noise moves the line up to
    # 2 m either way so it wanders like a real shore.
    shore_sd = np.where(inside, -shore_d, shore_d) + bt.fbm(X, Z, [(18.0, 0.7), (6.0, 0.3)], 31) * 2.0
    beach = base + shore_sd * 0.08
    H = bt.smoothstep(4.0, 12.0, shore_d) * (np.where(inside, bed, land) - beach) + beach
    wet = shore_sd < 0.0
    near_elev = H
    snow, rock = bt.snow_and_rock(H, H, NEAR, X, Z)
    rock *= ~wet
    dirt_d = np.minimum(track_d, np.maximum(road_d - ROAD_GRAVEL, 0.0))
    # Distance from the wandering waterline, so grass and the wet bank follow it, not the outline
    water_d = np.clip(shore_sd, 0.0, 25.5)
    for line, w in feats["water_lines"]:
        pts = bt.resample(line, 1.0)
        if np.any(np.max(np.abs(pts), axis=1) < 1100):
            water_d = np.minimum(water_d, np.maximum(bt.stamp_distance(pts, NEAR, RES, 12.0) - w * 0.5, 0))
    clear = bt.smoothstep(1.0, 4.0, dirt_d) * bt.smoothstep(0.5, 2.5, water_d)
    patchy = bt.fbm(X, Z, [(25.0, 1.0)], 21) * 0.5 + 0.5
    grass = clear * (1 - rock) * (1 - snow) * (0.6 + 0.4 * patchy)
    zero = np.zeros_like(X, dtype=np.uint8)
    near_h = (H - base).astype(np.float32)
    bt.save("near_height", near_h)
    bt.save("near_splat_a", np.stack([zero + 255, bt.to_u8(dirt_d * 10), bt.to_u8(water_d * 10), zero], -1))
    bt.save("near_splat_b", np.stack([bt.to_u8(snow * 255), bt.to_u8(rock * 255), bt.to_u8(grass * 255), zero], -1))
    outside = ~inside & (np.abs(X) < 700) & (np.abs(Z) < 750)
    print("near", near_h.min(), near_h.max(), "below water outside the lake:", int(np.sum(near_h[outside] < 0.0)))

    # Mid: 16 m grid, the near grid where it overlaps --------------------------------
    X, Z = bt.grid(MID)
    H = bt.sample_dem(m13, 13, X, Z)
    road_d, road_avg, _ = bt.stamp_distance(road, MID, RES, 40.0, road_h, sigma=10.0)
    road_t = 1 - bt.smoothstep(4.0, 24.0, road_d)
    H = H * (1 - road_t * 0.7) + road_avg * road_t * 0.7
    water = np.zeros(X.shape, dtype=bool)
    for poly in feats["lakes"] + [lake]:
        mask = bt.polygon_mask(poly, X, Z)
        if mask.any():
            H[mask] = np.minimum(H[mask], np.percentile(H[mask], 20))
            water |= mask
    inner = (np.abs(X) <= 1024) & (np.abs(Z) <= 1024)
    H[inner] = bt.bilinear(near_elev, NEAR, X[inner], Z[inner])
    mid_elev = H
    snow, rock = bt.snow_and_rock(H, H, MID, X, Z)
    track_d = np.minimum(bt.stamp_distance(tracks, MID, RES, 40.0), np.maximum(road_d - ROAD_GRAVEL, 0.0))
    water_d = np.where(water, 0.0, 255.0)
    for line, w in feats["water_lines"]:
        water_d = np.minimum(water_d, np.maximum(bt.stamp_distance(bt.resample(line, 4.0), MID, RES, 40.0) - w * 0.5, 0))
    bt.save("mid_height", (H - base).astype(np.float32))
    bt.save("mid_splat", np.stack([bt.to_u8(snow * 255), bt.to_u8(rock * 255), bt.to_u8(track_d), bt.to_u8(water_d)], -1))
    mid_snow_full, mid_rock_full = snow, rock
    bt.save("mid_road", np.full((bt.MID_ROAD_RES, bt.MID_ROAD_RES), 255, dtype=np.uint8))
    print("mid", H.min() - base, H.max() - base, "snow", round(float(snow.mean()), 3))

    # Far: 128 m grid, the mid grid where it overlaps --------------------------------
    X, Z = bt.grid(FAR)
    H = bt.sample_dem(m10, 10, X, Z)
    inner = (np.abs(X) <= 8192) & (np.abs(Z) <= 8192)
    H[inner] = bt.bilinear(mid_elev, MID, X[inner], Z[inner])
    bt.save("far_height", (H - base).astype(np.float32))
    far_elev = H
    snow, rock = bt.snow_and_rock(H, H, FAR, X, Z)
    snow[inner] = bt.bilinear(mid_snow_full, MID, X[inner], Z[inner])
    rock[inner] = bt.bilinear(mid_rock_full, MID, X[inner], Z[inner])
    bt.save("far_splat", np.stack([bt.to_u8(snow * 255), bt.to_u8(rock * 255)], -1))
    print("far", H.min() - base, H.max() - base)

    # Horizon: 1024 m grid out to 524 km ---------------------------------------------
    X, Z = bt.grid(HORIZON)
    m7 = bt.mosaic(7, HORIZON * (RES - 1) / 2 + 5000.0)
    H = bt.sample_dem(m7, 7, X, Z)
    inner = (np.abs(X) <= FAR * 512) & (np.abs(Z) <= FAR * 512)
    H[inner] = bt.bilinear(far_elev, FAR, X[inner], Z[inner])
    bt.save("horizon_height", (H - base).astype(np.float32))
    snow, rock = bt.snow_and_rock(H, H, HORIZON, X, Z)
    bt.save("horizon_splat", np.stack([bt.to_u8(snow * 255), bt.to_u8(rock * 255)], -1))
    print("horizon", H.min() - base, H.max() - base)

    meta = {
        "origin_lat": LAT0, "origin_lon": LON0, "base_elevation": base, "res": RES,
        "near_spacing": NEAR, "mid_spacing": MID, "far_spacing": FAR, "horizon_spacing": HORIZON,
        "mid_road_res": bt.MID_ROAD_RES, "mid_road_spacing": bt.MID_ROAD_SPACING,
        "road_half_width": 0.0, "road": [],
        "lake": [[round(x, 2), round(z, 2)] for x, z in lake],
    }
    json.dump(meta, open(os.path.join(bt.OUT, "meta.json"), "w"))


if __name__ == "__main__":
    main()
