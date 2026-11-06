"""Builds the Babusar Top terrain data from real elevation and OpenStreetMap data.

Elevation: AWS Terrain Tiles (Terrarium PNGs, mostly SRTM). Roads, buildings and water:
OpenStreetMap, via the Overpass API. Downloads are cached in ~/.cache/tourora_babusar.

Writes zstd-compressed raw grids to Assets/Babusar/Data, read by Scripts/babusar/terrain.gd:
  near_height  float32 1025x1025, 2 m apart, the walkable area within 1024 m of the pass
  mid_height   float32 1025x1025, 16 m apart, out to 8 km
  far_height   float32 1025x1025, 128 m apart, out to 65 km
  near_splat_a RGBA8 at the near grid: road, track and water distance (0.1 m units)
  near_splat_b RGBA8 at the near grid: snow, rock, grass density, slate (bare shale ground)
  mid_road     R8 2049x2049, 4 m apart, out to 4 km: road distance (0.25 m units)
  mid_splat    RGBA8 at the mid grid: snow, rock, track distance (1 m units), water distance (1 m units)
  far_splat    RG8 at the far grid: snow, rock
  horizon_height, horizon_splat: the same at 1024 m spacing, out to 524 km
and meta.json with the grid layout, map features and the road line.

Local coordinates: meters, X east, Z south, Y up, with the pass at the origin and Y = 0 at
the road over the pass. Run with: python3 build_terrain.py
"""

import json
import math
import os
import re
import time
import urllib.error
import urllib.parse
import urllib.request
from compression import zstd

import numpy as np
from PIL import Image

LAT0, LON0 = 35.1459047, 74.0466335  # OSM node 2433473451, the saddle of Babusar Pass
MLAT = 110574.0
MLON = math.cos(math.radians(LAT0)) * 111320.0
CACHE = os.path.expanduser("~/.cache/tourora_babusar")
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "Data")
UA = {"User-Agent": "TouroraMapBuilder/1.0 (Godot game terrain)"}
RES = 1025
NEAR_SPACING, MID_SPACING, FAR_SPACING, HORIZON_SPACING = 2.0, 16.0, 128.0, 1024.0
MID_ROAD_RES, MID_ROAD_SPACING = 2049, 4.0
ROAD_HALF = 3.5  # asphalt half width
ROAD_FLAT = 5.5  # road plus shoulders, fully flattened
ROAD_BLEND = 16.0  # cut and fill fades back into the slope by here
PLAZA = {"center": (-25.0, 8.0), "radii": (115.0, 42.0), "angle": -0.06}


def fetch(urls, path, data=None):
    """Downloads to path unless it's cached, trying each mirror in turn a few times"""
    if os.path.exists(path):
        return path
    urls = [urls] if isinstance(urls, str) else urls
    for attempt in range(6):
        url = urls[attempt % len(urls)]
        try:
            body = urllib.request.urlopen(urllib.request.Request(url, data=data, headers=UA), timeout=180).read()
            open(path, "wb").write(body)
            return path
        except urllib.error.HTTPError as e:
            if e.code not in (429, 502, 503, 504):
                raise
            time.sleep(15 * (attempt + 1))
    raise RuntimeError("download failed: " + path)


# Elevation -----------------------------------------------------------------------------

def tile_px(lat, lon, z):
    n = 2 ** z * 256
    return (lon + 180) / 360 * n, (1 - np.arcsinh(np.tan(np.radians(lat))) / np.pi) / 2 * n


def mosaic(z, half):
    """Terrarium tiles at zoom z covering half meters around the pass, as one height array"""
    x0, y1 = tile_px(LAT0 - half / MLAT, LON0 - half / MLON, z)
    x1, y0 = tile_px(LAT0 + half / MLAT, LON0 + half / MLON, z)
    xs = range(int(x0 // 256), int(x1 // 256) + 1)
    ys = range(int(y0 // 256), int(y1 // 256) + 1)
    rows = []
    for y in ys:
        row = []
        for x in xs:
            f = fetch(f"https://s3.amazonaws.com/elevation-tiles-prod/terrarium/{z}/{x}/{y}.png", f"{CACHE}/dem/{z}_{x}_{y}.png")
            a = np.asarray(Image.open(f).convert("RGB")).astype(np.float64)
            row.append(a[..., 0] * 256 + a[..., 1] + a[..., 2] / 256 - 32768)
        rows.append(np.concatenate(row, axis=1))
    return np.concatenate(rows, axis=0), xs.start * 256, ys.start * 256


def bspline_weights(t):
    t2, t3 = t * t, t * t * t
    return [(1 - t) ** 3 / 6, (3 * t3 - 6 * t2 + 4) / 6, (-3 * t3 + 3 * t2 + 3 * t + 1) / 6, t3 / 6]


def sample_dem(m, z, X, Z):
    """Smooth cubic B-spline sample of a mosaic at local X/Z. Smooths away the stair steps of
    the 30 m source data."""
    data, ox, oy = m
    lat = LAT0 - Z / MLAT
    lon = LON0 + X / MLON
    px, py = tile_px(lat, lon, z)
    px = px - ox - 0.5
    py = py - oy - 0.5
    ix = np.floor(px).astype(int)
    iy = np.floor(py).astype(int)
    wx = bspline_weights(px - ix)
    wy = bspline_weights(py - iy)
    out = np.zeros_like(X, dtype=np.float64)
    for j in range(4):
        yy = np.clip(iy + j - 1, 0, data.shape[0] - 1)
        for i in range(4):
            xx = np.clip(ix + i - 1, 0, data.shape[1] - 1)
            out += data[yy, xx] * wx[i] * wy[j]
    return out


def grid(spacing, res=RES):
    half = spacing * (res - 1) / 2
    xs = np.linspace(-half, half, res)
    return np.meshgrid(xs, xs)


def bilinear(a, spacing, X, Z):
    """Sample grid a (centered on the origin) at X/Z"""
    half = spacing * (a.shape[0] - 1) / 2
    px = (X + half) / spacing
    pz = (Z + half) / spacing
    ix = np.clip(np.floor(px).astype(int), 0, a.shape[1] - 2)
    iz = np.clip(np.floor(pz).astype(int), 0, a.shape[0] - 2)
    fx = np.clip(px - ix, 0, 1)
    fz = np.clip(pz - iz, 0, 1)
    return (a[iz, ix] * (1 - fx) + a[iz, ix + 1] * fx) * (1 - fz) + (a[iz + 1, ix] * (1 - fx) + a[iz + 1, ix + 1] * fx) * fz


# Noise and filters --------------------------------------------------------------------

def value_noise(X, Z, wavelength, seed):
    rng = np.random.default_rng(seed)
    lattice = rng.random((512, 512))
    px = X / wavelength + 1000.0
    pz = Z / wavelength + 1000.0
    ix = np.floor(px).astype(int)
    iz = np.floor(pz).astype(int)
    fx = px - ix
    fz = pz - iz
    fx = fx * fx * (3 - 2 * fx)
    fz = fz * fz * (3 - 2 * fz)
    g = lambda i, j: lattice[(iz + j) % 512, (ix + i) % 512]
    return (g(0, 0) * (1 - fx) + g(1, 0) * fx) * (1 - fz) + (g(0, 1) * (1 - fx) + g(1, 1) * fx) * fz


def fbm(X, Z, octaves, seed):
    return sum((value_noise(X, Z, w, seed + i) - 0.5) * 2 * a for i, (w, a) in enumerate(octaves))


def blur(a, sigma_cells):
    r = int(sigma_cells * 3) + 1
    k = np.exp(-0.5 * (np.arange(-r, r + 1) / sigma_cells) ** 2)
    k /= k.sum()
    p = np.pad(a, r, mode="edge")
    p = np.apply_along_axis(lambda v: np.convolve(v, k, mode="valid"), 0, p)
    return np.apply_along_axis(lambda v: np.convolve(v, k, mode="valid"), 1, p)


def smoothstep(e0, e1, x):
    t = np.clip((x - e0) / (e1 - e0), 0, 1)
    return t * t * (3 - 2 * t)


# Map features -------------------------------------------------------------------------

def xz(lat, lon):
    return ((lon - LON0) * MLON, -(lat - LAT0) * MLAT)


def load_osm():
    q = '[out:json][timeout:120];(way(35.08,73.97,35.21,74.12);node(35.118,74.010,35.174,74.083)[~"."~"."];);out geom tags;'
    path = fetch(["https://overpass-api.de/api/interpreter", "https://overpass.kumi.systems/api/interpreter"], f"{CACHE}/osm.json", urllib.parse.urlencode({"data": q}).encode())
    d = json.load(open(path))
    trunk = []
    feats = {"road": [], "tracks": [], "water_lines": [], "lakes": [], "buildings": [], "nodes": []}
    for e in d["elements"]:
        t = e.get("tags", {})
        if e["type"] == "node":
            feats["nodes"].append({"pos": xz(e["lat"], e["lon"]), "tags": t})
            continue
        if "geometry" not in e:
            continue
        pts = [xz(p["lat"], p["lon"]) for p in e["geometry"]]
        hw = t.get("highway")
        if hw == "trunk":
            trunk.append(pts)
        elif hw in ("track", "path", "unclassified", "footway"):
            feats["tracks"].append(pts)
        elif t.get("waterway") in ("stream", "river"):
            feats["water_lines"].append((pts, 2.0 if t["waterway"] == "stream" else 6.0))
        elif t.get("natural") == "water":
            feats["lakes"].append(pts)
        elif "building" in t:
            feats["buildings"].append({"outline": pts, "tags": t})
    feats["road"] = chain(trunk)
    return feats


def chain(ways):
    """Joins way pieces end to end into the longest single line through the pass"""
    ways = [list(w) for w in ways]
    best = []
    for start in range(len(ways)):
        for flip in (False, True):
            line = ways[start][::-1] if flip else list(ways[start])
            used = {start}
            grown = True
            while grown:
                grown = False
                for i, w in enumerate(ways):
                    if i in used:
                        continue
                    if math.dist(line[-1], w[0]) < 1.0:
                        line += w[1:]
                    elif math.dist(line[-1], w[-1]) < 1.0:
                        line += w[::-1][1:]
                    elif math.dist(line[0], w[-1]) < 1.0:
                        line = w[:-1] + line
                    elif math.dist(line[0], w[0]) < 1.0:
                        line = w[::-1][:-1] + line
                    else:
                        continue
                    used.add(i)
                    grown = True
            if len(line) > len(best):
                best = line
    return best


def resample(line, step):
    pts = [np.array(line[0], dtype=np.float64)]
    for a, b in zip(line[:-1], line[1:]):
        a = np.array(a, dtype=np.float64)
        b = np.array(b, dtype=np.float64)
        n = max(1, int(math.ceil(np.linalg.norm(b - a) / step)))
        for i in range(1, n + 1):
            pts.append(a + (b - a) * i / n)
    return np.array(pts)


def stamp_distance(points, spacing, res, radius, values=None, sigma=4.0):
    """Distance from each grid cell to the nearest of points, within radius. With values, also
    a Gaussian-weighted average of the values of nearby points, so where two hairpin legs at
    different heights come close the slope between them blends smoothly."""
    half = spacing * (res - 1) / 2
    dist = np.full((res, res), np.inf)
    wsum = np.zeros((res, res))
    vsum = np.zeros((res, res))
    r = int(math.ceil(radius / spacing))
    offs = np.arange(-r, r + 1)
    for k, p in enumerate(points):
        cx = int(round((p[0] + half) / spacing))
        cz = int(round((p[1] + half) / spacing))
        if cx < -r or cz < -r or cx > res + r or cz > res + r:
            continue
        x0, x1 = max(cx - r, 0), min(cx + r + 1, res)
        z0, z1 = max(cz - r, 0), min(cz + r + 1, res)
        if x0 >= x1 or z0 >= z1:
            continue
        gx = np.arange(x0, x1) * spacing - half
        gz = np.arange(z0, z1) * spacing - half
        d = np.sqrt((gx[None, :] - p[0]) ** 2 + (gz[:, None] - p[1]) ** 2)
        view = dist[z0:z1, x0:x1]
        np.minimum(view, d, out=view)
        if values is not None:
            w = np.exp(-(d / sigma) ** 2)
            wsum[z0:z1, x0:x1] += w
            vsum[z0:z1, x0:x1] += w * values[k]
    if values is None:
        return dist
    return dist, vsum / np.maximum(wsum, 1e-12), wsum


def polygon_mask(poly, X, Z):
    """1 inside the polygon, by even-odd ray casting"""
    inside = np.zeros(X.shape, dtype=bool)
    n = len(poly)
    for i in range(n):
        (x1, z1), (x2, z2) = poly[i], poly[(i + 1) % n]
        cond = ((z1 > Z) != (z2 > Z)) & (X < (x2 - x1) * (Z - z1) / ((z2 - z1) + 1e-12) + x1)
        inside ^= cond
    return inside


def plaza_distance(X, Z):
    """Rough signed distance to the edge of the parking area ellipse, negative inside"""
    c, s = math.cos(PLAZA["angle"]), math.sin(PLAZA["angle"])
    dx, dz = X - PLAZA["center"][0], Z - PLAZA["center"][1]
    u = (dx * c - dz * s) / PLAZA["radii"][0]
    v = (dx * s + dz * c) / PLAZA["radii"][1]
    r = np.sqrt(u * u + v * v)
    return (r - 1.0) * min(PLAZA["radii"])


# Masks ---------------------------------------------------------------------------------

def slope_and_curvature(H, spacing):
    gz, gx = np.gradient(H, spacing)
    slope = np.degrees(np.arctan(np.sqrt(gx * gx + gz * gz)))
    north = smoothstep(0.0, 0.5, gz / np.sqrt(1 + gx * gx + gz * gz))  # faces north when it rises to the south
    return slope, north


def snow_and_rock(H, elev, spacing, X, Z):
    slope, north = slope_and_curvature(H, spacing)
    # Gullies sit below the smoothed surface, ridges above it
    cells = max(1.0, 40.0 / spacing)
    hollow = blur(H, cells) - H
    noise = fbm(X, Z, [(60.0, 0.6), (18.0, 0.3), (6.0, 0.1)], 11)
    # Summer snow lingers in north-facing gullies, more of it higher up
    high = (elev - 4150.0) / 400.0 + np.clip((elev - 4400.0) / 250.0, 0, 4)
    score = north * 0.9 + np.clip(hollow / 6.0, -1, 1) * 0.8 + high + noise * 0.5
    # No snow around the pass in late summer; it lingers only on the high ridges a few km away
    away = smoothstep(2500.0, 4000.0, np.hypot(X, Z))
    snow = smoothstep(1.05, 1.35, score) * smoothstep(4300.0, 4500.0, elev) * away * (1 - smoothstep(42.0, 55.0, slope))
    rock = smoothstep(28.0, 42.0, slope + np.clip(-hollow, 0, 8) * 2.0 + noise * 12.0)
    return snow, rock


def to_u8(a):
    return np.clip(np.round(a), 0, 255).astype(np.uint8)


def save(name, array):
    raw = np.ascontiguousarray(array).tobytes()
    open(os.path.join(OUT, name + ".bin.zst"), "wb").write(zstd.compress(raw, 12))
    return len(raw)


def main():
    os.makedirs(f"{CACHE}/dem", exist_ok=True)
    os.makedirs(OUT, exist_ok=True)
    feats = load_osm()
    print("OSM: road points", len(feats["road"]), "tracks", len(feats["tracks"]), "lakes", len(feats["lakes"]))
    m13 = mosaic(13, 9500.0)
    m10 = mosaic(10, 70000.0)

    road = resample(feats["road"], 1.0)
    # Road surface height: the terrain under it, smoothed along the road so it climbs evenly
    road_ground = sample_dem(m13, 13, road[:, 0], road[:, 1])
    k = np.exp(-0.5 * (np.arange(-60, 61) / 20.0) ** 2)
    k /= k.sum()
    road_h = np.convolve(np.pad(road_ground, 60, mode="edge"), k, mode="valid")
    i0 = int(np.argmin(np.hypot(road[:, 0], road[:, 1])))
    base = float(road_h[i0])  # the road over the pass is Y = 0
    print("pass road elevation", round(base, 1))

    # Near: 2 m grid --------------------------------------------------------------
    X, Z = grid(NEAR_SPACING)
    ground = sample_dem(m13, 13, X, Z)
    detail = fbm(X, Z, [(45.0, 1.4), (14.0, 0.55), (5.0, 0.18)], 3)
    tracks = np.concatenate([resample(t, 1.0) for t in feats["tracks"]])
    track_d = stamp_distance(tracks, NEAR_SPACING, RES, 12.0)
    plaza_d = np.maximum(plaza_distance(X, Z) + fbm(X, Z, [(30.0, 9.0), (9.0, 3.0)], 31), 0.0)
    # Parking area: levelled to the road through it, keeping only a quarter of the saddle's own
    # tilt, so stalls and cars stand about level with the road. Its rim becomes a low bank.
    natural = blur(ground, 20.0)
    _, road_level, road_wt = stamp_distance(road, NEAR_SPACING, RES, 60.0, road_h, sigma=25.0)
    level = natural + 0.75 * (road_level - natural) * np.clip(road_wt * 4.0, 0, 1)
    plaza_h = blur(level, 6.0)
    plaza_t = 1 - smoothstep(0.0, 18.0, plaza_d)
    # Where the road crosses the parking area it lies on the same surface, so no cut forms
    on_plaza = bilinear(plaza_t, NEAR_SPACING, road[:, 0], road[:, 1])
    road_h = road_h * (1 - on_plaza) + (bilinear(plaza_h, NEAR_SPACING, road[:, 0], road[:, 1]) - 0.15) * on_plaza
    road_d, road_avg, road_w = stamp_distance(road, NEAR_SPACING, RES, ROAD_BLEND + 4, road_h)
    H = ground + detail * smoothstep(4.0, 25.0, np.minimum(road_d, plaza_d + 4.0))
    H = H * (1 - plaza_t) + plaza_h * plaza_t
    # Level pads under the buildings
    for b in feats["buildings"]:
        outline = np.array(b["outline"])
        if np.max(np.abs(outline)) > 1000:
            continue
        inside = polygon_mask(b["outline"], X, Z)
        pad = blur(inside.astype(np.float64), 2.0) > 0.02
        level = float(np.mean(H[inside])) if inside.any() else float(bilinear(H, NEAR_SPACING, *outline.mean(axis=0)))
        t = blur(pad.astype(np.float64), 2.0)
        H = H * (1 - t) + level * t
    road_t = 1 - smoothstep(ROAD_FLAT, ROAD_BLEND, road_d)
    H = H * (1 - road_t) + road_avg * road_t
    track_t = 1 - smoothstep(1.5, 5.0, track_d)
    H = H * (1 - track_t * 0.6) + blur(H, 2.0) * track_t * 0.6
    near_elev = H
    near_snow, near_rock = snow_and_rock(H, near_elev, NEAR_SPACING, X, Z)
    near_snow *= smoothstep(ROAD_HALF + 1.0, ROAD_HALF + 10.0, road_d)
    dirt_d = np.minimum(track_d, plaza_d)
    water_d = np.full(X.shape, 25.5)
    for line, w in feats["water_lines"]:
        pts = resample(line, 1.0)
        if np.any(np.max(np.abs(pts), axis=1) < 1100):
            water_d = np.minimum(water_d, np.maximum(stamp_distance(pts, NEAR_SPACING, RES, 12.0) - w * 0.5, 0))
    clear = smoothstep(ROAD_HALF + 1.0, ROAD_HALF + 4.0, road_d) * smoothstep(1.0, 4.0, dirt_d) * smoothstep(0.5, 2.5, water_d)
    patchy = fbm(X, Z, [(25.0, 1.0)], 21) * 0.5 + 0.5
    # Rain shadow on the Chilas side: grass thins out going north (matches the terrain shader)
    arid = smoothstep(30.0, -700.0, Z)
    # The top of the pass is bare soil strewn with shale, on the saddle and the ridges above it.
    # Grass comes back lower down, first in the hollows.
    hollow = blur(H, 20.0) - H
    slate = smoothstep(-120.0, -20.0, H - base + fbm(X, Z, [(160.0, 45.0), (50.0, 22.0), (15.0, 8.0)], 41) - np.clip(hollow, -4, 4) * 9.0)
    slate = np.clip(slate * (0.85 + 0.3 * patchy), 0, 1)
    grass = clear * (1 - near_rock) * (1 - near_snow) * (0.55 + 0.45 * patchy) * (1 - 0.7 * arid) * (1 - 0.88 * slate)
    near_h = (H - base).astype(np.float32)
    save("near_height", near_h)
    save("near_splat_a", np.stack([to_u8(road_d * 10), to_u8(dirt_d * 10), to_u8(water_d * 10), np.zeros_like(X, dtype=np.uint8)], -1))
    save("near_splat_b", np.stack([to_u8(near_snow * 255), to_u8(near_rock * 255), to_u8(grass * 255), to_u8(slate * 255)], -1))
    print("near", near_h.min(), near_h.max(), "snow", round(float(near_snow.mean()), 3), "rock", round(float(near_rock.mean()), 3))

    # Mid: 16 m grid, the near grid where it overlaps --------------------------------
    X, Z = grid(MID_SPACING)
    H = sample_dem(m13, 13, X, Z)
    road_d, road_avg, _ = stamp_distance(road, MID_SPACING, RES, 40.0, road_h, sigma=10.0)
    road_t = 1 - smoothstep(4.0, 24.0, road_d)
    H = H * (1 - road_t * 0.7) + road_avg * road_t * 0.7
    lake = np.zeros(X.shape, dtype=bool)
    for poly in feats["lakes"]:
        inside = polygon_mask(poly, X, Z)
        if inside.any():
            H[inside] = np.minimum(H[inside], np.percentile(H[inside], 20))
            lake |= inside
    inner = (np.abs(X) <= 1024) & (np.abs(Z) <= 1024)
    H[inner] = bilinear(near_elev, NEAR_SPACING, X[inner], Z[inner])
    mid_elev = H
    snow, rock = snow_and_rock(H, H, MID_SPACING, X, Z)
    snow *= smoothstep(8.0, 30.0, road_d)
    track_d = stamp_distance(tracks, MID_SPACING, RES, 40.0)
    water_d = np.where(lake, 0.0, 255.0)
    for line, w in feats["water_lines"]:
        water_d = np.minimum(water_d, np.maximum(stamp_distance(resample(line, 4.0), MID_SPACING, RES, 40.0) - w * 0.5, 0))
    save("mid_height", (H - base).astype(np.float32))
    save("mid_splat", np.stack([to_u8(snow * 255), to_u8(rock * 255), to_u8(track_d), to_u8(water_d)], -1))
    mid_snow_full, mid_rock_full = snow, rock
    Xr, Zr = grid(MID_ROAD_SPACING, MID_ROAD_RES)
    save("mid_road", to_u8(stamp_distance(road, MID_ROAD_SPACING, MID_ROAD_RES, 60.0) * 4))
    print("mid", H.min() - base, H.max() - base, "snow", round(float(snow.mean()), 3))

    # Far: 128 m grid, the mid grid where it overlaps --------------------------------
    X, Z = grid(FAR_SPACING)
    H = sample_dem(m10, 10, X, Z)
    inner = (np.abs(X) <= 8192) & (np.abs(Z) <= 8192)
    H[inner] = bilinear(mid_elev, MID_SPACING, X[inner], Z[inner])
    save("far_height", (H - base).astype(np.float32))
    far_elev = H
    snow, rock = snow_and_rock(H, H, FAR_SPACING, X, Z)
    mid_snow = bilinear(mid_snow_full, MID_SPACING, X[inner], Z[inner])
    mid_rock = bilinear(mid_rock_full, MID_SPACING, X[inner], Z[inner])
    snow[inner] = mid_snow
    rock[inner] = mid_rock
    save("far_splat", np.stack([to_u8(snow * 255), to_u8(rock * 255)], -1))
    print("far", H.min() - base, H.max() - base)

    # Horizon: 1024 m grid out to 524 km, so the ground reaches the horizon from the top ------
    X, Z = grid(HORIZON_SPACING)
    m7 = mosaic(7, HORIZON_SPACING * (RES - 1) / 2 + 5000.0)
    H = sample_dem(m7, 7, X, Z)
    inner = (np.abs(X) <= FAR_SPACING * 512) & (np.abs(Z) <= FAR_SPACING * 512)
    H[inner] = bilinear(far_elev, FAR_SPACING, X[inner], Z[inner])
    save("horizon_height", (H - base).astype(np.float32))
    snow, rock = snow_and_rock(H, H, HORIZON_SPACING, X, Z)
    save("horizon_splat", np.stack([to_u8(snow * 255), to_u8(rock * 255)], -1))
    print("horizon", H.min() - base, H.max() - base)

    near_road = [[round(float(x), 2), round(float(z), 2), round(float(h - base), 2)]
                 for (x, z), h in zip(road[::2], road_h[::2]) if abs(x) < 1100 and abs(z) < 1100]
    meta = {
        "origin_lat": LAT0, "origin_lon": LON0, "base_elevation": base, "res": RES,
        "near_spacing": NEAR_SPACING, "mid_spacing": MID_SPACING, "far_spacing": FAR_SPACING,
        "horizon_spacing": HORIZON_SPACING,
        "mid_road_res": MID_ROAD_RES, "mid_road_spacing": MID_ROAD_SPACING,
        "road_half_width": ROAD_HALF, "plaza": PLAZA, "road": near_road,
        "buildings": [b for b in feats["buildings"] if np.hypot(*np.mean(b["outline"], axis=0)) < 1100],
        "nodes": [n for n in feats["nodes"] if np.hypot(*n["pos"]) < 1100],
    }
    json.dump(meta, open(os.path.join(OUT, "meta.json"), "w"))


if __name__ == "__main__":
    main()
