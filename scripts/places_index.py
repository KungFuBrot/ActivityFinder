"""Builds app/assets/places.json, the list behind the place search, and data/postcodes.json. Run by hand, about once a year.

Sources: GeoNames postal codes (https://download.geonames.org/export/zip/), CC BY 4.0, and the postal code areas
of OpenStreetMap, ODbL. GeoNames also lists companies with a postal code of their own, and nothing in its rows says so
for certain. The areas tell which codes belong to a place, and they fill the codes that GeoNames lacks.
"""

import io
import re
import zipfile

from common import PLACES, POSTCODES, distance_km, fetch, write
from places import overpass

AREAS = '[out:json][timeout:170];area["ISO3166-1"="DE"][admin_level=2]->.d;relation["boundary"="postal_code"]["postal_code"](area.d);out tags center;'

# Areas of a single company, which are named after it.
COMPANIES = {"33333": "Gütersloh", "60255": "Frankfurt am Main"}


def tidy(name):
    """ "Chemnitz, Sachsen" -> "Chemnitz", "Hagenburg Hagenburg" -> "Hagenburg" """
    words = name.split(", ")[0].split()
    half = len(words) // 2
    return " ".join(words[:half] if half and words[:half] == words[half:] else words)


def short(name):
    """ "Neustadt (Dosse) u.a." -> "Neustadt" """
    return re.split(r"\s*[,(/]|\s+u\.\s?a\.", name)[0].strip()


def postal_areas():
    """Postal code -> middle of its area and the first place in its name: "15936 Dahme u.a." -> Dahme."""
    areas = {}
    for area in overpass(AREAS):
        code, middle = area["tags"]["postal_code"], area["center"]
        if re.fullmatch(r"\d{5}", code):
            name = re.sub(r"^\d+\s*", "", area["tags"].get("note", ""))
            areas[code] = (middle["lat"], middle["lon"], COMPANIES.get(code) or short(name))
    return areas


def main():
    areas = postal_areas()
    if len(areas) < 8000:
        raise SystemExit(f"only {len(areas)} postal code areas")
    archive = zipfile.ZipFile(io.BytesIO(fetch("https://download.geonames.org/export/zip/DE.zip")))
    towns, codes = {}, {}

    def add(key, code, lat, lon):
        # One town with many codes is one entry; towns of the same name in other districts stay apart.
        town = towns.setdefault(key, {"codes": set(), "points": []})
        town["codes"].add(code)
        town["points"].append((lat, lon))
        codes.setdefault(code, []).append((lat, lon, key[0]))

    exact = set()
    for line in archive.read("DE.txt").decode("utf-8").splitlines():
        cells = line.split("\t")
        code, name, state, district, accuracy = cells[1], tidy(cells[2]), cells[4], cells[7], cells[11]
        # Companies never have an accuracy, but some real places have none either.
        if accuracy or code in areas and code not in COMPANIES:
            add((name, state, district), code, float(cells[9]), float(cells[10]))
        if accuracy:
            exact.add(code)

    def middle(points):
        return tuple(round(sum(p[i] for p in points) / len(points), 4) for i in (0, 1))

    # Codes without an exact row: GeoNames has only a village there or nothing at all.
    for code in sorted(set(areas) - exact):
        lat, lon, name = areas[code]
        near = sorted((distance_km(middle(town["points"]), (lat, lon)), key) for key, town in towns.items())
        same = next((key for km, key in near if key[0] == name and km < 25), None)
        if same and code not in towns[same]["codes"] or not same and code not in codes:
            add(same or (name, *near[0][1][1:]), code, lat, lon)

    missing = sorted(set(areas) - set(codes))
    if missing or not all(key[0] for key in towns):
        raise SystemExit(f"postal codes without a town: {missing}")
    rows = [[key[0], " ".join(sorted(town["codes"])), key[1], *middle(town["points"])] for key, town in towns.items()]
    # First in the search: places that a postal code area is named after, and among these the ones with many codes, the large towns.
    main_places = {(areas[code][2], code) for code in areas}
    rows.sort(key=lambda r: (not any((short(r[0]), code) in main_places for code in r[1].split()), -len(r[1].split()), r[0]))
    source = "GeoNames, CC BY 4.0; postal code areas: OpenStreetMap contributors, ODbL"
    size = write(PLACES, {"source": source, "places": rows})
    # Villages can share a code: then its position is the middle of them.
    write(POSTCODES, {"source": source, "codes": {code: [*middle(points), points[0][2]] for code, points in sorted(codes.items())}})
    print(f"{len(codes)} postal codes, {len(rows)} places, {size // 1024} KB")


if __name__ == "__main__":
    main()
