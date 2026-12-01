#!/usr/bin/env python3
"""Строит карты уровней из реальных данных OpenStreetMap (© участники OpenStreetMap, ODbL).

Запуск: python tools/osm_maps.py [id ...]
Результат: maps/<id>.json (для игры) и previews/<id>.png (для проверки глазами).
Нужны пакеты: shapely, osm2geojson, matplotlib.
"""
import json
import math
import os
import random
import sys
import time
import urllib.parse
import urllib.request
from collections import deque

import osm2geojson
from shapely import affinity
from shapely.geometry import (GeometryCollection, LineString, MultiLineString,
                              MultiPolygon, Point, Polygon, box, shape)
from shapely.ops import linemerge, polygonize, transform, unary_union
from shapely.prepared import prep

PX = 7.0          # пикселей на метр
CELL = 20         # размер клетки сетки проходимости, px
UNIT_R = 16       # «радиус» бойца для сетки, px
W_M, H_M = 560.0, 400.0  # размер карты в метрах

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
CFG = json.load(open(os.path.join(ROOT, "tools", "maps_config.json"), encoding="utf-8"))
OUT = os.path.join(ROOT, "maps")
PREV = os.path.join(ROOT, "previews")
UA = "IzmailShooterMapBuilder/1.0 (github.com/nadinvasilchenko2891-design/IzmailShooter)"
OVERPASS = [
    "https://overpass-api.de/api/interpreter",
    "https://overpass.kumi.systems/api/interpreter",
    "https://maps.mail.ru/osm/tools/overpass/api/interpreter",
]

ROAD_W = {  # ширина дорог, метры
    "motorway": 16, "trunk": 14, "primary": 13, "secondary": 11, "tertiary": 9,
    "motorway_link": 8, "trunk_link": 8, "primary_link": 8, "secondary_link": 8, "tertiary_link": 7,
    "residential": 7, "unclassified": 7, "living_street": 6, "road": 6, "service": 4.5,
    "pedestrian": 6, "footway": 3, "path": 2, "cycleway": 2.5, "steps": 4, "track": 3, "bridleway": 2,
}
CAR_ROADS = {"motorway", "trunk", "primary", "secondary", "tertiary", "residential", "unclassified",
             "living_street", "road", "motorway_link", "trunk_link", "primary_link", "secondary_link",
             "tertiary_link", "service"}


def http(url, data=None, timeout=200):
    req = urllib.request.Request(url, data=data, headers={"User-Agent": UA})
    with urllib.request.urlopen(req, timeout=timeout) as r:
        return r.read()


def geocode(queries):
    for q in queries:
        url = "https://nominatim.openstreetmap.org/search?" + urllib.parse.urlencode(
            {"q": q, "format": "json", "limit": 1})
        try:
            res = json.loads(http(url, timeout=60))
        except Exception as e:  # noqa
            print("  геокодер ошибка:", e)
            res = []
        time.sleep(1.2)
        if res:
            print(f"  найдено по «{q}»: {res[0]['display_name']}")
            return float(res[0]["lat"]), float(res[0]["lon"])
        print(f"  не найдено: «{q}»")
    raise SystemExit("Не удалось найти место: %s" % queries)


def overpass(s, w, n, e):
    bb = f"{s},{w},{n},{e}"
    q = f"""[out:json][timeout:90];
(
  way["building"]({bb}); relation["building"]({bb});
  way["highway"]({bb});
  way["railway"~"^(tram|rail|light_rail|narrow_gauge)$"]({bb});
  way["natural"~"^(water|wood|scrub|beach|sand|bare_rock|grassland|heath|coastline)$"]({bb});
  way["waterway"~"^(riverbank|dock|river|canal)$"]({bb});
  way["water"]({bb});
  way["landuse"]({bb});
  way["leisure"~"^(park|garden|pitch|playground|marina|stadium)$"]({bb});
  relation["leisure"~"^(park|garden)$"]({bb});
  way["amenity"~"^(parking|fountain)$"]({bb});
  way["place"="square"]({bb}); relation["place"="square"]({bb});
  way["area:highway"]({bb});
  way["man_made"~"^(pier|quay|breakwater)$"]({bb});
  way["aerialway"]({bb});
  way["piste:type"]({bb});
  way["barrier"~"^(wall|city_wall|retaining_wall)$"]({bb});
  way["historic"~"^(citywalls|castle|fort)$"]({bb});
  node["natural"="tree"]({bb});
  node["historic"~"^(monument|memorial)$"]({bb});
  way["historic"~"^(monument|memorial)$"]({bb});
  node["amenity"="fountain"]({bb});
  node["tourism"="artwork"]["name"]({bb});
);
out geom;"""
    return op_query(q)


def op_query(q, tries=3):
    last = None
    for attempt in range(tries):
        for url in OVERPASS:
            try:
                print("  Overpass:", url)
                raw = http(url, urllib.parse.urlencode({"data": q}).encode(), timeout=100)
                return json.loads(raw)
            except Exception as ex:  # noqa
                last = ex
                print("   ошибка:", ex)
                time.sleep(15)
    raise SystemExit("Overpass недоступен: %s" % last)


def water_relations(s, w, n, e):
    """Большие реки/озёра-отношения: только линии внутри рамки (без скачивания всей реки)."""
    bb = f"{s},{w},{n},{e}"
    q = f"""[out:json][timeout:90];
(
  relation["natural"="water"]({bb});
  relation["waterway"="riverbank"]({bb});
  relation["water"]({bb});
  relation["landuse"~"^(basin|reservoir)$"]({bb});
);
out geom({bb});"""
    data = op_query(q)
    lines = []
    for el in data.get("elements", []):
        for mem in el.get("members", []):
            if mem.get("type") != "way":
                continue
            seq = []
            for pt in mem.get("geometry") or []:
                if pt is None:
                    if len(seq) >= 2:
                        lines.append(seq)
                    seq = []
                else:
                    seq.append((pt["lon"], pt["lat"]))
            if len(seq) >= 2:
                lines.append(seq)
    print("  отношений воды:", len(data.get("elements", [])), "отрезков:", len(lines))
    return lines


def is_water_at(lat, lon):
    q = f"""[out:json][timeout:60];
is_in({lat},{lon})->.a;
(area.a["natural"="water"]; area.a["waterway"="riverbank"]; area.a["water"]; area.a["landuse"~"^(basin|reservoir)$"];);
out ids;"""
    try:
        d = op_query(q, tries=2)
        return len(d.get("elements", [])) > 0
    except SystemExit:
        return False


def polys_of(g):
    if g.is_empty:
        return []
    if isinstance(g, Polygon):
        return [g]
    if isinstance(g, MultiPolygon):
        return list(g.geoms)
    if isinstance(g, GeometryCollection):
        out = []
        for x in g.geoms:
            out += polys_of(x)
        return out
    return []


def lines_of(g):
    if g.is_empty:
        return []
    if isinstance(g, LineString):
        return [g]
    if isinstance(g, MultiLineString):
        return list(g.geoms)
    if isinstance(g, GeometryCollection):
        out = []
        for x in g.geoms:
            out += lines_of(x)
        return out
    return []


def flat(coords):
    out = []
    for x, y in coords:
        out += [round(x, 1), round(y, 1)]
    return out


def ring(p):
    c = list(p.exterior.coords)[:-1]
    return flat(c)


def build(m):
    mid = m["id"]
    print(f"== {mid}")
    if "lat" in m and "lon" in m:
        lat0, lon0 = m["lat"], m["lon"]
        try:
            geocode(m.get("query", [])[:1])  # только для лога
        except SystemExit:
            pass
    else:
        lat0, lon0 = geocode(m["query"])
    lat0 += m.get("shift_n_m", 0.0) / 110540.0
    lon0 += m.get("shift_e_m", 0.0) / (111320.0 * math.cos(math.radians(lat0)))
    print(f"  центр: {lat0:.6f}, {lon0:.6f}")

    w_m, h_m = m.get("w_m", W_M), m.get("h_m", H_M)
    W, H = w_m * PX, h_m * PX
    kx = 111320.0 * math.cos(math.radians(lat0))
    ky = 110540.0
    pad = 60.0
    s, n = lat0 - (h_m / 2 + pad) / ky, lat0 + (h_m / 2 + pad) / ky
    w, e = lon0 - (w_m / 2 + pad) / kx, lon0 + (w_m / 2 + pad) / kx

    def proj(x, y, z=None):
        return ((x - lon0) * kx + w_m / 2) * PX, (h_m / 2 - (y - lat0) * ky) * PX

    def m2px(xm, ym):  # метры от центра (x — восток, y — север) -> px
        return (xm + w_m / 2) * PX, (h_m / 2 - ym) * PX

    data = overpass(s, w, n, e)
    time.sleep(2)
    wr_lines = water_relations(s, w, n, e)
    print("  элементов OSM:", len(data.get("elements", [])))
    try:
        fc = osm2geojson.json2geojson(data)
    except Exception as ex:  # noqa
        print("  не удалось собрать отношения, пробую без них:", ex)
        data["elements"] = [el for el in data["elements"] if el.get("type") != "relation"]
        fc = osm2geojson.json2geojson(data)
    clip = box(0, 0, W, H)
    big = box(-200, -200, W + 200, H + 200)

    buildings, water, green, sand, paved, fountains_p = [], [], [], [], [], []
    roads, rails, walls, lifts, pistes, coast = [], [], [], [], [], []
    trees, monuments, fountains, labels = [], [], [], []
    river_lines = []

    for f in fc["features"]:
        tags = (f.get("properties") or {}).get("tags") or {}
        try:
            g = shape(f["geometry"])
        except Exception:  # noqa
            continue
        if g.is_empty:
            continue
        g = transform(proj, g)
        if isinstance(g, Point):
            if not clip.contains(g):
                continue
            if tags.get("natural") == "tree":
                trees.append(g)
            elif tags.get("historic") in ("monument", "memorial") or tags.get("tourism") == "artwork":
                monuments.append((g, tags.get("name", "")))
            elif tags.get("amenity") == "fountain":
                fountains.append(g)
            continue
        if not g.is_valid:
            g = g.buffer(0)
        polys = polys_of(g)
        lns = lines_of(g)
        if polys:
            if "building" in tags or tags.get("building:part"):
                for p in polys:
                    p = p.intersection(clip)
                    for q in polys_of(p):
                        if q.area > 6 * PX * PX:
                            buildings.append((q, tags))
                continue
            nat, lu, lei = tags.get("natural", ""), tags.get("landuse", ""), tags.get("leisure", "")
            if nat == "water" or tags.get("waterway") in ("riverbank", "dock") or lu in ("reservoir", "basin") \
                    or "water" in tags and nat in ("", "water"):
                water += [q for p in polys for q in polys_of(p.intersection(big))]
                if tags.get("name"):
                    labels.append({"p": None, "t": tags["name"], "area": sum(p.area for p in polys), "geom": unary_union(polys).intersection(clip)})
                continue
            if tags.get("amenity") == "fountain":
                fountains_p += [q for p in polys for q in polys_of(p.intersection(clip))]
                continue
            if tags.get("barrier") in ("wall", "city_wall", "retaining_wall") or tags.get("historic") == "citywalls":
                for p in polys:
                    walls += [q for q in polys_of(p.exterior.buffer(max(1.2, 2.0 if tags.get("barrier") == "city_wall" else 0.8) * PX).intersection(clip))]
                continue
            if tags.get("historic") in ("monument", "memorial"):
                c = unary_union(polys).centroid
                if clip.contains(c):
                    monuments.append((c, tags.get("name", "")))
                continue
            kind = None
            if lu in ("forest",) or nat in ("wood",):
                kind = "forest"
            elif lei in ("park", "garden", "playground") or lu in ("grass", "meadow", "recreation_ground", "village_green", "cemetery", "orchard", "allotments") or nat in ("scrub", "grassland", "heath"):
                kind = "grass"
            elif lei in ("pitch", "stadium"):
                kind = "pitch"
            if tags.get("piste:type"):
                pistes += [q for p in polys for q in polys_of(p.intersection(clip))]
                continue
            if kind:
                green += [(q, kind) for p in polys for q in polys_of(p.intersection(clip))]
                continue
            if nat in ("beach", "sand"):
                sand += [q for p in polys for q in polys_of(p.intersection(clip))]
                continue
            if nat == "bare_rock":
                sand += [q for p in polys for q in polys_of(p.intersection(clip))]
                continue
            if tags.get("place") == "square" or tags.get("highway") == "pedestrian" or tags.get("area:highway") \
                    or tags.get("amenity") == "parking" or tags.get("man_made") in ("pier", "quay", "breakwater") \
                    or lu in ("railway", "industrial", "commercial", "retail", "construction", "port"):
                k = "square" if tags.get("place") == "square" or tags.get("highway") == "pedestrian" else ("road" if tags.get("area:highway") or tags.get("amenity") == "parking" else "lot")
                paved += [(q, k) for p in polys for q in polys_of(p.intersection(clip))]
                if tags.get("place") == "square" and tags.get("name"):
                    labels.append({"p": None, "t": tags["name"], "area": sum(p.area for p in polys) * 3, "geom": unary_union(polys).intersection(clip)})
                continue
            if tags.get("highway") and not polys[0].is_empty:
                lns = [p.exterior for p in polys]
            else:
                continue
        if lns:
            hw = tags.get("highway")
            if tags.get("natural") == "coastline":
                coast += [l for l in lns]
                continue
            if hw and hw in ROAD_W:
                if tags.get("area") == "yes":
                    continue
                wpx = float(ROAD_W[hw]) * PX
                if tags.get("lanes", "").isdigit() and hw in CAR_ROADS:
                    wpx = max(wpx, int(tags["lanes"]) * 3.3 * PX)
                k = "car" if hw in CAR_ROADS else ("steps" if hw == "steps" else "foot")
                for l in lns:
                    for c in lines_of(l.intersection(big)):
                        roads.append((c, wpx, k, hw, tags.get("bridge") == "yes"))
                continue
            if tags.get("railway"):
                for l in lns:
                    rails += lines_of(l.intersection(clip))
                continue
            if tags.get("barrier") in ("wall", "city_wall", "retaining_wall") or tags.get("historic") == "citywalls":
                wdt = 2.0 if tags.get("barrier") == "city_wall" or tags.get("historic") == "citywalls" else 0.9
                for l in lns:
                    walls += polys_of(l.buffer(wdt * PX, cap_style=2).intersection(clip))
                continue
            if tags.get("waterway") in ("river", "canal"):
                try:
                    wid = float(str(tags.get("width", "")).split()[0])
                except Exception:  # noqa
                    wid = 22.0 if tags.get("waterway") == "river" else 10.0
                for l in lns:
                    for c in lines_of(l.intersection(big)):
                        river_lines.append((c, max(6.0, min(wid, 60.0))))
                continue
            if tags.get("aerialway"):
                for l in lns:
                    lifts += lines_of(l.intersection(clip))
                continue
            if tags.get("piste:type"):
                for l in lns:
                    pistes += polys_of(l.buffer(15 * PX).intersection(clip))
                continue

    # Реки и озёра из отношений: режем рамку линиями берегов и спрашиваем, где вода
    if wr_lines:
        segs_px = [LineString([proj(x, y) for x, y in seq]) for seq in wr_lines]
        segs_px = [l for l in segs_px if l.length > 0]
        noded = unary_union([big.boundary] + [l.intersection(big) for l in segs_px])
        cand = [p for p in polygonize(noded) if p.area > 50 * PX * PX]
        print("  кусков для проверки на воду:", len(cand))
        for p in sorted(cand, key=lambda x: -x.area)[:12]:
            pp_ = prep(p)
            bl = sum(b.intersection(p).area for b, _ in buildings if pp_.intersects(b))
            rl = sum(r[0].intersection(p).length for r in roads if not r[4] and r[2] == "car" and pp_.intersects(r[0]))
            dens = rl / max(p.area, 1.0)
            is_w = bl < 0.01 * p.area and dens < 0.0006
            print(f"   кусок {p.area / PX / PX:.0f} м²: здания {bl / max(p.area, 1) * 100:.1f}%, дороги {dens:.5f} -> {'вода' if is_w else 'суша'}")
            if is_w:
                water.append(p)

    # Море по береговой линии: суша слева от линии, вода справа (в осях карты y вниз -> знак меняется)
    if coast:
        merged = lines_of(linemerge(unary_union([c.intersection(big) for c in coast])))
        if merged:
            noded = unary_union([big.boundary] + merged)
            segs = []
            for l in merged:
                cs = list(l.coords)
                segs += list(zip(cs[:-1], cs[1:]))
            for p in polygonize(noded):
                pt = p.representative_point()
                best, bd = None, 1e18
                for a, b in segs:
                    ax, ay = a
                    bx, by = b
                    dx, dy = bx - ax, by - ay
                    L = dx * dx + dy * dy or 1e-9
                    t = max(0.0, min(1.0, ((pt.x - ax) * dx + (pt.y - ay) * dy) / L))
                    d = (ax + t * dx - pt.x) ** 2 + (ay + t * dy - pt.y) ** 2
                    if d < bd:
                        bd, best = d, (a, b)
                if best:
                    (ax, ay), (bx, by) = best
                    cross = (bx - ax) * (pt.y - ay) - (by - ay) * (pt.x - ax)
                    if cross > 0:
                        water.append(p)
        print("  море по береговой линии:", len(coast), "линий")

    wu0 = unary_union([p.buffer(0) for p in water]) if water else Polygon()
    for line, wid in river_lines:
        mid_pt = line.interpolate(0.5, normalized=True)
        if wu0.is_empty or not wu0.buffer(2 * PX).contains(mid_pt):
            water.append(line.buffer(wid / 2 * PX))
    if river_lines:
        print("  реки линиями:", len(river_lines))
    water_u = unary_union([p.buffer(0) for p in water]).intersection(clip) if water else Polygon()
    water = [p for p in polys_of(water_u.simplify(0.8 * PX)) if p.area > 30 * PX * PX]
    land_holes = []
    for p in polys_of(water_u):
        for hole in p.interiors:
            hp = Polygon(hole)
            if hp.area > 30 * PX * PX:
                land_holes.append(hp)

    bld_u = unary_union([b for b, _ in buildings]) if buildings else Polygon()
    walls_u = unary_union(walls) if walls else Polygon()

    # Корабли (их нет в данных карты)
    ships = []
    for sdef in m.get("ships", []):
        cx, cy = m2px(sdef["x_m"], sdef["y_m"])
        L, B = sdef.get("len_m", 110) * PX, sdef.get("w_m", 18) * PX
        hull = Polygon([(-L / 2, -B / 2), (L / 2 - B, -B / 2), (L / 2, 0), (L / 2 - B, B / 2), (-L / 2, B / 2)])
        hull = affinity.rotate(hull, -sdef.get("angle", 0), origin=(0, 0))
        hull = affinity.translate(hull, cx, cy)
        ships.append({"pts": ring(hull), "c": [cx, cy], "len": L, "w": B, "a": math.radians(-sdef.get("angle", 0)),
                      "name": sdef.get("name", ""), "color": sdef.get("color", [0.6, 0.16, 0.14])})
    ships_u = unary_union([Polygon(list(zip(s["pts"][0::2], s["pts"][1::2]))) for s in ships]) if ships else Polygon()

    # Машины у обочин — укрытия
    rnd = random.Random(mid)
    car_roads = [r for r in roads if r[2] == "car" and r[3] not in ("motorway", "trunk", "service")]
    blocked_for_cars = unary_union([bld_u.buffer(0.8 * PX), water_u, walls_u, ships_u])
    cars = []
    car_polys = []
    for line, wpx, k, hw, br in car_roads:
        L = line.length
        d = rnd.uniform(10, 40) * PX
        while d < L and len(cars) < 55:
            p0 = line.interpolate(d)
            p1 = line.interpolate(min(L, d + 2.0))
            ang = math.atan2(p1.y - p0.y, p1.x - p0.x)
            side = rnd.choice([-1, 1])
            off = wpx / 2 - 1.3 * PX
            nx, ny = -math.sin(ang) * side * off, math.cos(ang) * side * off
            cx, cy = p0.x + nx, p0.y + ny
            car = affinity.rotate(box(-2.3 * PX, -0.95 * PX, 2.3 * PX, 0.95 * PX), ang, origin=(0, 0), use_radians=True)
            car = affinity.translate(car, cx, cy)
            if clip.buffer(-10).contains(car) and not car.intersects(blocked_for_cars) and not any(car.buffer(1.5 * PX).intersects(c) for c in car_polys):
                car_polys.append(car)
                cars.append({"p": [round(cx, 1), round(cy, 1)], "a": round(ang, 3), "c": rnd.randrange(6)})
            d += rnd.uniform(18, 55) * PX

    # Деревья: из данных + в лесах и парках
    tree_list = []
    no_tree = unary_union([bld_u.buffer(1.5 * PX), water_u, walls_u, ships_u] + [c for c in car_polys] +
                          [r[0].buffer(r[1] / 2 + 1.5 * PX) for r in roads if r[2] == "car"])
    no_tree_p = prep(no_tree)
    for t in trees[:450]:
        if not no_tree_p.contains(t):
            tree_list.append([round(t.x, 1), round(t.y, 1), round(rnd.uniform(2.6, 4.0) * PX, 1)])
    for poly, kind in green:
        if kind not in ("forest", "grass"):
            continue
        dens = 1.0 / (70 * PX * PX) if kind == "forest" else 1.0 / (650 * PX * PX)
        cnt = min(int(poly.area * dens), 450 if kind == "forest" else 60)
        if cnt <= 0:
            continue
        pp = prep(poly)
        minx, miny, maxx, maxy = poly.bounds
        tries = 0
        while cnt > 0 and tries < cnt * 30:
            tries += 1
            pt = Point(rnd.uniform(minx, maxx), rnd.uniform(miny, maxy))
            if pp.contains(pt) and not no_tree_p.contains(pt):
                if all((pt.x - a) ** 2 + (pt.y - b) ** 2 > (3.5 * PX) ** 2 for a, b, _ in tree_list[-40:]):
                    tree_list.append([round(pt.x, 1), round(pt.y, 1), round(rnd.uniform(2.8, 4.4) * PX, 1)])
                    cnt -= 1
        if len(tree_list) > 900:
            break

    mon_list = []
    for g, name in monuments:
        mon_list.append({"p": [round(g.x, 1), round(g.y, 1)], "name": name})
    fnt_list = [{"p": [round(g.x, 1), round(g.y, 1)], "r": 4.5 * PX} for g in fountains]
    for p in fountains_p:
        c = p.centroid
        fnt_list.append({"p": [round(c.x, 1), round(c.y, 1)], "r": round(max(3.0 * PX, math.sqrt(p.area / math.pi)), 1)})

    # Препятствия для сетки
    obst = [bld_u, walls_u, water_u, ships_u] + car_polys
    obst += [Point(t[0], t[1]).buffer(0.9 * PX) for t in tree_list]
    obst += [Point(mm["p"][0], mm["p"][1]).buffer(2.4 * PX) for mm in mon_list]
    obst += [Point(f["p"][0], f["p"][1]).buffer(f["r"]) for f in fnt_list]
    obst_u = unary_union([o for o in obst if not o.is_empty])
    blocked = prep(obst_u.buffer(UNIT_R))
    cols, rows = int(math.ceil(W / CELL)), int(math.ceil(H / CELL))
    grid = [[1] * cols for _ in range(rows)]
    for r in range(rows):
        for c in range(cols):
            x, y = (c + 0.5) * CELL, (r + 0.5) * CELL
            if x < 30 or y < 30 or x > W - 30 or y > H - 30:
                continue
            if not blocked.contains(Point(x, y)):
                grid[r][c] = 0
    # Оставляем только самую большую связанную область
    comp = [[-1] * cols for _ in range(rows)]
    best_id, best_n, cid = -1, 0, 0
    for r in range(rows):
        for c in range(cols):
            if grid[r][c] == 0 and comp[r][c] < 0:
                q = deque([(r, c)])
                comp[r][c] = cid
                nn = 0
                while q:
                    a, b = q.popleft()
                    nn += 1
                    for da, db in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                        x2, y2 = a + da, b + db
                        if 0 <= x2 < rows and 0 <= y2 < cols and grid[x2][y2] == 0 and comp[x2][y2] < 0:
                            comp[x2][y2] = cid
                            q.append((x2, y2))
                if nn > best_n:
                    best_n, best_id = nn, cid
                cid += 1
    for r in range(rows):
        for c in range(cols):
            if grid[r][c] == 0 and comp[r][c] != best_id:
                grid[r][c] = 2
    free_share = best_n / float(cols * rows)
    print(f"  проходимо: {free_share * 100:.0f}% клеток")

    sx, sy = m2px(*m.get("spawn_m", [-w_m * 0.36, 0.0]))
    best, bs = None, -1e18
    for r in range(rows):
        for c in range(cols):
            if grid[r][c] != 0:
                continue
            x, y = (c + 0.5) * CELL, (r + 0.5) * CELL
            d = math.hypot(x - sx, y - sy)
            if d > 900:
                continue
            openness = 0
            for dr in range(-4, 5):
                for dc in range(-4, 5):
                    r2, c2 = r + dr, c + dc
                    if 0 <= r2 < rows and 0 <= c2 < cols and grid[r2][c2] == 0:
                        openness += 1
            score = openness * 10 - d / 12.0
            if score > bs:
                bs, best = score, (x, y)
    if best is None:
        for r in range(rows):
            for c in range(cols):
                if grid[r][c] == 0:
                    best = ((c + 0.5) * CELL, (r + 0.5) * CELL)
                    break
            if best:
                break
    spawn = [round(best[0], 1), round(best[1], 1)]

    # Подписи: самые крупные названные объекты
    for b, tags in buildings:
        if tags.get("name") and b.area > 900 * PX * PX:
            labels.append({"p": None, "t": tags["name"], "area": b.area, "geom": b})
    for mm in mon_list:
        if mm["name"]:
            labels.append({"p": [mm["p"][0], mm["p"][1] + 4 * PX], "t": mm["name"], "area": 1e9})
    lab_out = []
    labels.sort(key=lambda x: -x["area"])
    used = []
    for lb in labels:
        if lb["p"] is None:
            gg = lb["geom"]
            if gg.is_empty:
                continue
            rp = gg.representative_point()
            lb["p"] = [rp.x, rp.y]
        x, y = lb["p"]
        if any(abs(x - a) < 260 and abs(y - b) < 50 for a, b in used):
            continue
        used.append((x, y))
        lab_out.append({"p": [round(x, 1), round(y, 1)], "t": lb["t"][:40]})
        if len(lab_out) >= 12:
            break

    out = {
        "id": mid, "center": [lat0, lon0], "px_per_m": PX, "size": [W, H], "ground": m.get("ground", "urban"),
        "cell": CELL, "cols": cols, "rows": rows, "grid": ["".join(str(v) for v in row) for row in grid],
        "spawn": spawn,
        "water": [ring(p) for p in water],
        "land": [ring(p.simplify(0.8 * PX)) for p in land_holes],
        "green": [{"pts": ring(p.simplify(0.8 * PX)), "k": k} for p, k in green if p.area > 20 * PX * PX],
        "sand": [ring(p.simplify(0.8 * PX)) for p in sand if p.area > 20 * PX * PX],
        "paved": [{"pts": ring(p.simplify(0.5 * PX)), "k": k} for p, k in paved if p.area > 15 * PX * PX],
        "pistes": [ring(p.simplify(1.5 * PX)) for p in pistes if p.area > 50 * PX * PX],
        "roads": [{"pts": flat(l.simplify(0.4 * PX).coords), "w": round(w_, 1), "k": k, "br": br}
                  for l, w_, k, hw, br in roads if l.length > 2],
        "rails": [flat(l.simplify(0.5 * PX).coords) for l in rails if l.length > 2],
        "buildings": [{"pts": ring(b.simplify(0.35 * PX)), "k": _bkind(t)} for b, t in buildings
                      if len(b.simplify(0.35 * PX).exterior.coords) >= 4],
        "walls": [ring(p.simplify(0.3 * PX)) for p in polys_of(walls_u) if p.area > 2 * PX * PX],
        "lifts": [flat(l.coords) for l in lifts],
        "trees": tree_list,
        "monuments": mon_list,
        "fountains": fnt_list,
        "cars": cars,
        "ships": ships,
        "labels": lab_out,
    }
    os.makedirs(OUT, exist_ok=True)
    with open(os.path.join(OUT, mid + ".json"), "w", encoding="utf-8") as fh:
        json.dump(out, fh, ensure_ascii=False, separators=(",", ":"))
    print(f"  здания {len(out['buildings'])}, дороги {len(out['roads'])}, вода {len(out['water'])}, "
          f"деревья {len(tree_list)}, машины {len(cars)}, памятники {len(mon_list)}, фонтаны {len(fnt_list)}")
    preview(out)


def _bkind(t):
    b = t.get("building", "yes")
    if b in ("church", "cathedral", "chapel") or t.get("amenity") == "place_of_worship":
        return "church"
    if b in ("industrial", "warehouse", "hangar", "garages", "garage", "shed", "service", "storage_tank"):
        return "industrial"
    if b in ("house", "detached", "semidetached_house", "hut", "cabin", "chalet", "bungalow"):
        return "house"
    if t.get("historic") or t.get("building") in ("castle", "tower", "fortress") or t.get("castle_type"):
        return "historic"
    if b in ("apartments", "residential", "dormitory"):
        return "apartments"
    return "other"


def preview(o):
    import matplotlib
    matplotlib.use("Agg")
    import matplotlib.pyplot as plt
    from matplotlib.patches import Polygon as MP
    W, H = o["size"]
    fig = plt.figure(figsize=(W / 300, H / 300), dpi=100)
    ax = fig.add_axes([0, 0, 1, 1])
    ax.set_xlim(0, W)
    ax.set_ylim(H, 0)
    ax.axis("off")
    ground = {"urban": "#9c9a94", "grass": "#6f8a55", "snow": "#e8edf3"}[o["ground"]]
    ax.add_patch(MP([(0, 0), (W, 0), (W, H), (0, H)], color=ground))

    def poly(fl, color, z=1, alpha=1.0):
        pts = list(zip(fl[0::2], fl[1::2]))
        if len(pts) >= 3:
            ax.add_patch(MP(pts, closed=True, color=color, zorder=z, alpha=alpha, lw=0))

    for g in o["green"]:
        poly(g["pts"], {"forest": "#3f6b3a", "grass": "#7aa35a", "pitch": "#5f9a50"}[g["k"]], 1)
    for p in o["paved"]:
        poly(p["pts"], "#b8b4ab", 2)
    for p in o["water"]:
        poly(p, "#3f74a8", 3)
    for p in o["land"]:
        poly(p, ground, 3.5)
    for r in o["roads"]:
        pts = list(zip(r["pts"][0::2], r["pts"][1::2]))
        xs, ys = zip(*pts)
        ax.plot(xs, ys, color="#3c3c40" if r["k"] == "car" else "#c9c4b8", lw=max(0.5, r["w"] / 3.0), zorder=4, solid_capstyle="round")
    for b in o["buildings"]:
        poly(b["pts"], "#c98d6c" if b["k"] in ("historic", "church") else "#d9d4c7", 5)
    for p in o["walls"]:
        poly(p, "#8d8270", 5)
    for t in o["trees"]:
        ax.add_patch(plt.Circle((t[0], t[1]), t[2], color="#2f5e2c", zorder=6))
    for c in o["cars"]:
        ax.add_patch(plt.Circle(tuple(c["p"]), 10, color="#d33", zorder=6))
    for mm in o["monuments"]:
        ax.add_patch(plt.Circle(tuple(mm["p"]), 18, color="#ffcc00", zorder=7))
    for f in o["fountains"]:
        ax.add_patch(plt.Circle(tuple(f["p"]), f["r"], color="#7fc4ff", zorder=7))
    for s in o["ships"]:
        poly(s["pts"], "#ffffff", 7)
    ax.add_patch(plt.Circle(tuple(o["spawn"]), 30, color="#00ff66", zorder=9))
    for lb in o["labels"]:
        ax.text(lb["p"][0], lb["p"][1], lb["t"], fontsize=7, color="white", zorder=10, ha="center",
                bbox=dict(facecolor="black", alpha=0.4, lw=0, pad=1))
    os.makedirs(PREV, exist_ok=True)
    fig.savefig(os.path.join(PREV, o["id"] + ".png"))
    plt.close(fig)


if __name__ == "__main__":
    only = set(sys.argv[1:])
    for m in CFG["maps"]:
        if only and m["id"] not in only:
            continue
        build(m)
        time.sleep(3)
