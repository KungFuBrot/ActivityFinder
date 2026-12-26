"""Builds app/assets/europe.json, the place search of the camping page. Run by hand, about once a year.

Towns from 1,000 people, and well-known islands, lakes and regions, with German names, so that "Venedig" and "Gardasee" are found.
Source: GeoNames (https://download.geonames.org/export/dump/), CC BY 4.0.

A row: name, name on the spot if it differs, country, latitude, longitude, kind (t town, i island, l lake, r region).
"""

import io
import json
import re
import sys
import zipfile
from concurrent.futures import ThreadPoolExecutor

import common
from common import COUNTRIES, EUROPE, distance_km, fetch, in_europe, write

# The language of the names on the spot, where people read Latin letters
LANGUAGE = {
    "IT": "it", "FR": "fr", "ES": "es", "PT": "pt", "NL": "nl", "BE": "nl", "LU": "fr", "DK": "da", "SE": "sv", "NO": "no", "FI": "fi", "IS": "is", "EE": "et",
    "LV": "lv", "LT": "lt", "PL": "pl", "CZ": "cs", "SK": "sk", "HU": "hu", "SI": "sl", "HR": "hr", "BA": "bs", "AL": "sq", "RO": "ro", "MD": "ro", "SM": "it", "MC": "fr",
}
KINDS = {"ISL": "i", "ISLS": "i", "LK": "l", "LKS": "l", "ADM1": "r", "ADM2": "r", "RGN": "r", "RGNH": "r", "PEN": "r", "CST": "r", "MTS": "r", "UPLD": "r"}
KNOWN = 6  # a place with names in this many languages is well known, even if the German name is no different
# Well known, but not recognised as such: number at GeoNames -> German name
EXTRA = {
    "3055597": "Plattensee", "3153871": "Hardangervidda", "2830098": "Spreewald", "2841177": "Sauerland", "2842490": "Sächsische Schweiz", "2867454": "Müritz",
    "2925502": "Fränkische Schweiz", "2958342": "Allgäu", "12076808": "Ostseeküste", "2967682": "Vogesen", "3177545": "Dolomiten", "6942289": "Cinque Terre",
    "3147088": "Lofoten", "3132044": "Vesterålen", "2931919": "Eifel", "3127668": "Costa Brava", "2520935": "Costa Blanca", "2510850": "Costa del Sol",
    "3123825": "Costa Dorada", "3192177": "Rab", "7290409": "Kefalonia", "2272034": "Alentejo", "3007671": "Languedoc", "3030964": "Burgund", "3035875": "Auvergne",
    "3203807": "Bohinj-See", "7894239": "Skutarisee", "2766813": "Salzkammergut", "2963517": "Kerry", "2965232": "Connemara",
    "3196838": "Kvarner-Bucht", "2658136": "Vierwaldstättersee", "765055": "Masuren", "2745666": "Veluwe", "2676651": "Småland", "2646943": "Schottische Highlands",
}
OFFICIAL = re.compile(r"(?i)kreis|bezirk|gemeinde|kommune|stadt |provinz |region |département|departement|municip|county|općina|občina")
LATIN = re.compile(r"^[\x20-\u024f\u1e00-\u1eff’‘]+$")


def country(code):
    def lines(folder):
        archive = zipfile.ZipFile(io.BytesIO(fetch(f"https://download.geonames.org/export/dump/{folder}{code}.zip")))
        return [line.split("\t") for line in archive.read(f"{code}.txt").decode("utf-8").splitlines()]

    german, local, languages = {}, {}, {}
    for row in lines("alternatenames/"):
        place, language, name, flags = row[1], row[2], row[3], [*row[4:8], "", "", "", ""]
        if 2 <= len(language) <= 3:
            languages.setdefault(place, set()).add(language)
        preferred, colloquial, historic = flags[0] == "1", flags[2] == "1", flags[3] == "1"
        if historic or colloquial or not LATIN.match(name):
            continue
        for wanted, names in (("de", german), (LANGUAGE.get(code), local)):
            if language == wanted and (preferred or place not in names):
                names[place] = re.sub(r"^(?:Kanton|Insel) ", "", name)
    result = []
    for row in lines(""):
        place, name, lat, lon, group, feature, people = row[0], row[1], float(row[4]), float(row[5]), row[6], row[7], int(row[14] or 0)
        if not in_europe(lat, lon):
            continue
        if group == "P" and people >= 1000 and feature not in ("PPLX", "PPLQ", "PPLH", "PPLW"):
            kind, weight = "t", people
        elif place in EXTRA:
            kind, weight = KINDS.get(feature, "r"), 200_000
            german[place] = EXTRA[place]
        elif feature in KINDS and (place in german or len(languages.get(place, ())) >= KNOWN) and not OFFICIAL.search(german.get(place, name)):
            kind, weight = KINDS[feature], 200_000 if len(languages.get(place, ())) >= KNOWN else 2_000
        else:
            continue
        there = name if code == "DE" else local.get(place) or name
        shown = german.get(place) or there
        result.append((weight, [shown, there if there != shown and code != "DE" else "", code, round(lat, 4), round(lon, 4), kind]))
    return result


def main():
    if "--raw" in sys.argv:
        common.raw_folder = sys.argv[sys.argv.index("--raw") + 1]
    with ThreadPoolExecutor(5) as pool:
        rows = [row for part in pool.map(country, COUNTRIES) for row in part]
    rows.sort(key=lambda r: (-r[0], r[1][0]))
    seen, places = {}, []
    for _, row in rows:
        # An island is often there as a region too, a town as its district.
        same = seen.setdefault((row[0], row[2]), [])
        if all(distance_km(row[3:5], other) > 60 for other in same):
            same.append(row[3:5])
            places.append(row)
    size = write(EUROPE, {"source": "GeoNames, CC BY 4.0", "places": places})
    print(f"{len(places)} places, {size // 1024} KB")


if __name__ == "__main__":
    main()
