"""Builds app/assets/places.json, the list behind the place search, and data/postcodes.json. Run by hand, about once a year.

Source: GeoNames postal codes (https://download.geonames.org/export/zip/), CC BY 4.0.
"""

import io
import zipfile

from common import PLACES, POSTCODES, fetch, write

def main():
    archive = zipfile.ZipFile(io.BytesIO(fetch("https://download.geonames.org/export/zip/DE.zip")))
    towns, codes = {}, {}
    for line in archive.read("DE.txt").decode("utf-8").splitlines():
        cells = line.split("\t")
        code, name, state, district, accuracy = cells[1], cells[2], cells[4], cells[7], cells[11]
        if not accuracy:
            continue  # companies and offices with a postal code of their own
        # One town with many codes is one entry; towns of the same name in other districts stay apart.
        town = towns.setdefault((name, state, district), {"codes": [], "points": []})
        if code not in town["codes"]:
            town["codes"].append(code)
        town["points"].append((float(cells[9]), float(cells[10])))
        codes.setdefault(code, []).append((float(cells[9]), float(cells[10]), name))
    rows = []
    for (name, state, _), town in towns.items():
        lat, lon = (sum(p[i] for p in town["points"]) / len(town["points"]) for i in (0, 1))
        rows.append([name, " ".join(sorted(town["codes"])), state, round(lat, 4), round(lon, 4)])
    # Many codes mean a large town: these come first in the search.
    rows.sort(key=lambda r: (-len(r[1].split()), r[0]))
    size = write(PLACES, {"source": "GeoNames, CC BY 4.0", "places": rows})
    # Villages can share a code: then its position is the middle of them.
    middle = {c: [*(round(sum(p[i] for p in points) / len(points), 4) for i in (0, 1)), points[0][2]] for c, points in sorted(codes.items())}
    write(POSTCODES, {"source": "GeoNames, CC BY 4.0", "codes": middle})
    print(f"{len(middle)} postal codes, {len(rows)} places, {size // 1024} KB")


if __name__ == "__main__":
    main()
