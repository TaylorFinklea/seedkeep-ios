#!/usr/bin/env python3
"""Build the bundled ZIP climate table for the app.

Writes Seedkeep/Resources/Climate/zip_climate.csv (columns zip,lat,lon,zone) from two
public sources, downloaded on 2026-12-04 and pinned by SHA-256 below:

- ZIP list and coordinates: U.S. Census Bureau, 2024 ZCTA Gazetteer (INTPTLAT/INTPTLONG,
  written exactly as Census gives them).
- Zones: PRISM Climate Group, Oregon State University, 2023 USDA Plant Hardiness Zone Map
  data. A ZCTA takes its zone from PRISM's ZIP-code files. A ZCTA those files do not list
  takes the zone of the 2023 zone shapefile at its Census point.

Frost dates are not stored per ZIP: the app derives them from the zone with the 26-entry
table in Seedkeep/Core/Climate/ZoneFrostDates.swift. Every zone written must be in it.

Idempotent: the same inputs always produce the same bytes. The output is written to a
temporary file and replaces the table only after every check passes.

Usage:
    python3 -I scripts/build-climate-resources.py <source-dir>

<source-dir> holds the seven files in SOURCES, as downloaded. Keep it outside the checkout.
"""
import csv
import hashlib
import io
import math
import os
import re
import statistics
import struct
import sys
import tempfile
import zipfile
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parent.parent
OUTPUT = REPO_ROOT / "Seedkeep" / "Resources" / "Climate" / "zip_climate.csv"
FROST_TABLE = REPO_ROOT / "Seedkeep" / "Core" / "Climate" / "ZoneFrostDates.swift"

PRISM_ZIP_FILES = {
    "phzm_us_zipcode_2023.csv": "bd5a10ad97d6442784421a488e0ddfb775c44ee64b0b4166f6508495c3a1283c",
    "phzm_ak_zipcode_2023.csv": "726bf7821c7ff73e390f148e0f68a431f2d9b3b95dcaff417c567c8090f39c70",
    "phzm_hi_zipcode_2023.csv": "c8f5d24bb83e126691673f2a15da24aaf575b02549fa3e0ab40fb5111bcc971b",
    "phzm_pr_zipcode_2023.csv": "ab71e6c925acbe30e4baea43de59dfc7cb42f3665c1458a4c61f0ecd646418b4",
}
PRISM_SHAPEFILES = {
    "phzm_us_zones_shp_2023.zip": "626f7cb3d59b0560ed5a3fbdcac39cf7a0e1bf1bfa67465fb52f1a0c2f7d9e7f",
    "phzm_hi_zones_shp_2023.zip": "eee35c5f22aec1467bdc479fc14432612a8798a194c6a8d1a5d0d7470f881bcf",
}
GAZETTEER_ZIP = "2024_Gaz_zcta_national.zip"
GAZETTEER_SHA256 = "7b85c04a131672f58b38a950eb82855d5fd4054f0bd9bc3f69aa28897a714e3d"
GAZETTEER_MEMBER = "2024_Gaz_zcta_national.txt"
SOURCES = {**PRISM_ZIP_FILES, **PRISM_SHAPEFILES, GAZETTEER_ZIP: GAZETTEER_SHA256}

# What the pinned inputs above produce. A change to any count or to the left-out set fails the
# build, so a reader bug cannot quietly drop ZIPs.
EXPECTED_GAZETTEER = 33_791
EXPECTED_DIRECT = 33_475
EXPECTED_SAMPLED = 299
# SHA-256 of the sorted "zip,zone\n" lines for the 299 shapefile ZIPs, as independently
# reproduced in review on 2026-12-04.
EXPECTED_SAMPLED_SHA256 = "3316196147c30a137fec97ae48ce390162680efffca5967af7eb37a4eb39ed1c"
EXPECTED_LEFT_OUT = {
    # U.S. Virgin Islands, Guam, Northern Mariana Islands and American Samoa: no PRISM layer.
    "00802", "00820", "00830", "00840", "00850", "00851", "96799", "96910", "96913",
    "96915", "96916", "96917", "96928", "96929", "96950", "96951", "96952",
}


def fail(message):
    print(f"[build-climate-resources] ERROR: {message}", file=sys.stderr)
    sys.exit(1)


def read_verified(source_dir, name):
    path = source_dir / name
    if not path.is_file():
        fail(f"missing input: {path}")
    data = path.read_bytes()
    digest = hashlib.sha256(data).hexdigest()
    if digest != SOURCES[name]:
        fail(f"{name}: SHA-256 {digest} does not match the pinned {SOURCES[name]}")
    return data


def frost_zones():
    """The zone keys of ZoneFrostDates.table, such as "7a"."""
    zones = set(re.findall(r'"(\d{1,2}[ab])"\s*:', FROST_TABLE.read_text(encoding="utf-8")))
    if len(zones) != 26:
        fail(f"expected 26 zones in {FROST_TABLE.name}, parsed {len(zones)}")
    return zones


def finite_coordinate(text, low, high, what, zip_code):
    try:
        value = float(text)
    except ValueError:
        fail(f"{zip_code}: {what} {text!r} is not a number")
    if not math.isfinite(value) or not low <= value <= high:
        fail(f"{zip_code}: {what} {text!r} is out of range")
    return value


def load_gazetteer(data):
    """ZIP -> (lat text, lon text, lat, lon), from the Gazetteer zip, read in memory."""
    with zipfile.ZipFile(io.BytesIO(data)) as archive:
        text = archive.read(GAZETTEER_MEMBER).decode("utf-8")
    reader = csv.reader(io.StringIO(text), delimiter="\t")
    header = [name.strip() for name in next(reader)]
    try:
        id_col, lat_col, lon_col = header.index("GEOID"), header.index("INTPTLAT"), header.index("INTPTLONG")
    except ValueError:
        fail(f"unexpected Gazetteer header: {header}")
    rows = {}
    for record in reader:
        fields = [field.strip() for field in record]
        zip_code = fields[id_col]
        if not re.fullmatch(r"[0-9]{5}", zip_code):
            fail(f"malformed Gazetteer ZIP: {zip_code!r}")
        if zip_code in rows:
            fail(f"duplicate Gazetteer ZIP: {zip_code}")
        lat_text, lon_text = fields[lat_col], fields[lon_col]
        lat = finite_coordinate(lat_text, -90, 90, "latitude", zip_code)
        lon = finite_coordinate(lon_text, -180, 180, "longitude", zip_code)
        rows[zip_code] = (lat_text, lon_text, lat, lon)
    return rows


def load_prism_zones(source_dir):
    """ZIP -> zone across PRISM's four ZIP-code files."""
    zones = {}
    for name in PRISM_ZIP_FILES:
        text = read_verified(source_dir, name).decode("utf-8")
        reader = csv.DictReader(io.StringIO(text))
        reader.fieldnames = [field.strip() for field in reader.fieldnames]
        if "zipcode" not in reader.fieldnames or "zone" not in reader.fieldnames:
            fail(f"{name}: unexpected header {reader.fieldnames}")
        seen = set()
        for record in reader:
            raw = record["zipcode"].strip()
            if not re.fullmatch(r"[0-9]{1,5}", raw):
                fail(f"{name}: malformed ZIP {record['zipcode']!r}")
            zip_code = raw.zfill(5)
            zone = record["zone"].strip().lower()
            if zip_code in seen:
                fail(f"{name}: duplicate ZIP {zip_code}")
            seen.add(zip_code)
            if zones.setdefault(zip_code, zone) != zone:
                fail(f"{zip_code}: PRISM files disagree ({zones[zip_code]} and {zone})")
    return zones


# ---------- zone shapefiles (polygon shapes, NAD83 degrees) ----------

def read_dbf_zones(data):
    count, header_length, record_length = struct.unpack("<xxxxIHH", data[:12])
    if len(data) < header_length + count * record_length:
        fail("zone .dbf is shorter than its header says")
    fields, offset = [], 32
    while data[offset] != 0x0D:
        name = data[offset:offset + 11].split(b"\0")[0].decode("ascii")
        fields.append((name, data[offset + 16]))
        offset += 32
    zones = []
    for index in range(count):
        record = data[header_length + index * record_length: header_length + (index + 1) * record_length]
        if record[0] != 0x20:
            fail(f"zone .dbf record {index} is deleted or malformed")
        position, values = 1, {}
        for name, length in fields:
            values[name] = record[position:position + length].decode("latin-1").strip()
            position += length
        zones.append(values["zone"].lower())
    return zones


def read_shp_polygons(data):
    file_code, file_words = struct.unpack(">i20xi", data[:28])
    if file_code != 9994 or file_words * 2 != len(data):
        fail("zone .shp header is not a shapefile header for this file")
    shapes, offset = [], 100
    while offset < len(data):
        _, content_words = struct.unpack(">ii", data[offset:offset + 8])
        offset += 8
        shape_type = struct.unpack("<i", data[offset:offset + 4])[0]
        if shape_type == 0:
            shapes.append([])
        elif shape_type == 5:
            part_count, point_count = struct.unpack("<ii", data[offset + 36:offset + 44])
            parts = list(struct.unpack(f"<{part_count}i", data[offset + 44:offset + 44 + 4 * part_count]))
            point_offset = offset + 44 + 4 * part_count
            coords = struct.unpack(f"<{2 * point_count}d", data[point_offset:point_offset + 16 * point_count])
            parts.append(point_count)
            rings = []
            for start, end in zip(parts, parts[1:]):
                ring = [(coords[2 * j], coords[2 * j + 1]) for j in range(start, end)]
                if len(ring) < 4:
                    fail(f"polygon ring with {len(ring)} points")
                xs, ys = [p[0] for p in ring], [p[1] for p in ring]
                rings.append(((min(xs), min(ys), max(xs), max(ys)), ring))
            shapes.append(rings)
        else:
            fail(f"unsupported shape type {shape_type}")
        offset += content_words * 2
    return shapes


def load_shapefile(data):
    with zipfile.ZipFile(io.BytesIO(data)) as archive:
        names = archive.namelist()

        def member(suffix):
            found = [n for n in names if n.lower().endswith(suffix)]
            if len(found) != 1:
                fail(f"expected one {suffix} in the zone shapefile, found {found}")
            return found[0]

        shp, dbf, prj = member(".shp"), member(".dbf"), member(".prj")
        if "GCS_North_American_1983" not in archive.read(prj).decode("ascii"):
            fail(f"{shp}: not in NAD83 geographic degrees")
        shapes = read_shp_polygons(archive.read(shp))
        zones = read_dbf_zones(archive.read(dbf))
    if len(shapes) != len(zones):
        fail(f"{shp}: {len(shapes)} shapes but {len(zones)} records")
    features = [(zone, rings) for zone, rings in zip(zones, shapes) if rings]
    boxes = [box for _, rings in features for box, _ in rings]
    extent = (min(b[0] for b in boxes), min(b[1] for b in boxes), max(b[2] for b in boxes), max(b[3] for b in boxes))
    return extent, features


def zones_at(features, lat, lon):
    """The set of zones whose polygon holds the point, by the even-odd rule over all its rings
    (outer rings and holes alike), plus the set of zones with the point on an edge. A ring whose
    bounding box misses the point adds no crossings. Each edge is taken lower end first, so a
    shared edge gives the same answer in both polygons."""
    inside_zones, edge_zones = set(), set()
    for zone, rings in features:
        inside = False
        for (x0, y0, x1, y1), ring in rings:
            if not (x0 <= lon <= x1 and y0 <= lat <= y1):
                continue
            for (xa, ya), (xb, yb) in zip(ring, ring[1:] + ring[:1]):
                if ya > yb:
                    xa, ya, xb, yb = xb, yb, xa, ya
                if (min(xa, xb) <= lon <= max(xa, xb) and ya <= lat <= yb
                        and (xb - xa) * (lat - ya) == (yb - ya) * (lon - xa)):
                    edge_zones.add(zone)
                if ya <= lat < yb and lon < (xb - xa) * (lat - ya) / (yb - ya) + xa:
                    inside = not inside
        if inside:
            inside_zones.add(zone)
    return inside_zones, edge_zones


def haversine_km(lat1, lon1, lat2, lon2):
    p = math.pi / 180
    h = (math.sin((lat2 - lat1) * p / 2) ** 2
         + math.cos(lat1 * p) * math.cos(lat2 * p) * math.sin((lon2 - lon1) * p / 2) ** 2)
    return 2 * 6371 * math.asin(math.sqrt(h))


def report_against_previous(rows):
    if not OUTPUT.is_file():
        return
    with OUTPUT.open(newline="", encoding="utf-8") as handle:
        previous = {r["zip"]: r for r in csv.DictReader(handle)}
    current = {zip_code: (lat, lon, zone) for zip_code, lat, lon, zone in rows}
    added = sorted(set(current) - set(previous))
    removed = sorted(set(previous) - set(current))
    shared = sorted(set(current) & set(previous))
    changes = [(z, previous[z]["zone"], current[z][2]) for z in shared if previous[z]["zone"] != current[z][2]]
    shifts = sorted(haversine_km(float(previous[z]["lat"]), float(previous[z]["lon"]),
                                 float(current[z][0]), float(current[z][1])) for z in shared)
    print(f"Against the previous table: {len(added)} added, {len(removed)} removed, {len(shared)} shared")
    print(f"  added: {' '.join(added) or '-'}")
    print(f"  removed: {' '.join(removed) or '-'}")
    print(f"  zone changes ({len(changes)}): " + (" ".join(f"{z}:{a}>{b}" for z, a, b in changes) or "-"))
    if shifts:
        def pct(q):
            return shifts[int(q * (len(shifts) - 1))]
        print(f"  coordinate shift km: median {statistics.median(shifts):.2f}, p90 {pct(0.9):.2f}, "
              f"p99 {pct(0.99):.2f}, max {shifts[-1]:.1f}, over 25 km {sum(s > 25 for s in shifts)}")


def main(argv):
    if len(argv) != 2:
        fail("usage: build-climate-resources.py <source-dir>")
    source_dir = Path(argv[1]).resolve()
    if source_dir == REPO_ROOT or REPO_ROOT in source_dir.parents:
        fail("keep the source directory outside the checkout")

    known_zones = frost_zones()
    gazetteer = load_gazetteer(read_verified(source_dir, GAZETTEER_ZIP))
    prism = load_prism_zones(source_dir)
    layers = [load_shapefile(read_verified(source_dir, name)) for name in PRISM_SHAPEFILES]

    rows, direct, sampled, left_out = [], 0, [], []
    for zip_code in sorted(gazetteer):
        lat_text, lon_text, lat, lon = gazetteer[zip_code]
        zone = prism.get(zip_code)
        if zone is not None:
            direct += 1
        else:
            hits = set()
            for (x0, y0, x1, y1), features in layers:
                if x0 <= lon <= x1 and y0 <= lat <= y1:
                    inside_zones, edge_zones = zones_at(features, lat, lon)
                    hits |= inside_zones | edge_zones
            if len(hits) > 1:
                fail(f"{zip_code}: point is in or on the edge of more than one zone {sorted(hits)}")
            if not hits:
                left_out.append(zip_code)
                continue
            zone = hits.pop()
            sampled.append((zip_code, zone))
        if zone not in known_zones:
            fail(f"{zip_code}: zone {zone!r} is not in {FROST_TABLE.name}")
        rows.append((zip_code, lat_text, lon_text, zone))

    if direct + len(sampled) + len(left_out) != len(gazetteer):
        fail("counts do not reconcile with the Gazetteer")
    if len(rows) != direct + len(sampled):
        fail("rows written do not equal direct plus sampled")
    if (len(gazetteer), direct, len(sampled)) != (EXPECTED_GAZETTEER, EXPECTED_DIRECT, EXPECTED_SAMPLED):
        fail(f"counts changed: {len(gazetteer)} ZCTAs, {direct} direct, {len(sampled)} sampled")
    sampled_digest = hashlib.sha256("".join(f"{z},{zone}\n" for z, zone in sorted(sampled)).encode()).hexdigest()
    if sampled_digest != EXPECTED_SAMPLED_SHA256:
        fail(f"shapefile zone assignments changed: digest {sampled_digest}")
    if set(left_out) != EXPECTED_LEFT_OUT:
        fail(f"left-out ZIPs changed: {sorted(set(left_out) ^ EXPECTED_LEFT_OUT)}")

    print(f"Gazetteer ZCTAs: {len(gazetteer)}")
    print(f"  zoned from PRISM ZIP files: {direct}")
    print(f"  zoned from the zone shapefile at the Census point: {len(sampled)}")
    print(f"  left out (no zone at the point): {len(left_out)} {' '.join(left_out)}")
    report_against_previous(rows)

    OUTPUT.parent.mkdir(parents=True, exist_ok=True)
    fd, temp = tempfile.mkstemp(dir=OUTPUT.parent, prefix=".zip_climate.", suffix=".csv")
    with os.fdopen(fd, "w", encoding="utf-8", newline="\n") as handle:
        handle.write("zip,lat,lon,zone\n")
        for zip_code, lat_text, lon_text, zone in rows:
            handle.write(f"{zip_code},{lat_text},{lon_text},{zone}\n")
    os.chmod(temp, 0o644)
    os.replace(temp, OUTPUT)
    print(f"Wrote {len(rows)} rows to {OUTPUT}")


if __name__ == "__main__":
    main(sys.argv)
