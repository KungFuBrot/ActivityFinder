"""Things to do and camp sites from OpenStreetMap (ODbL), brought into one form.

A place: n name, k kind, y/x position, c town, u address, h opening hours, i 1 if it is indoors, w 1 if it suits wheelchairs,
g 1 if free of charge.
A camp site: n name, k "camp" or "van", y/x, c town, cc country, st street, u, tel, h, o equipment as letters (see EQUIPMENT), p charge,
g 1 if free of charge, cap size, str stars, nc 1 for simple places without service.
"""

import json
import re

from common import fetch, in_europe, in_germany, link, plain

OVERPASS = ("https://overpass-api.de/api/interpreter", "https://overpass.private.coffee/api/interpreter")
AREA = 'area["ISO3166-1"="DE"][admin_level=2]->.de;'

QUERY_PLACES = f"""[out:json][timeout:170];{AREA}(
nwr["tourism"~"^(zoo|theme_park|aquarium|museum)$"]["name"](area.de);
nwr["leisure"~"^(water_park|miniature_golf|ice_rink|trampoline_park|indoor_play|bowling_alley|escape_game|swimming_area|bathing_place|high_ropes_course)$"](area.de);
nwr["leisure"="swimming_pool"]["name"]["access"!~"private|customers|members|no"](area.de);
nwr["leisure"~"^(sports_centre|sports_hall)$"]["sport"~"swimming|climbing|ice_skating|trampoline"]["name"](area.de);
nwr["sport"~"climbing_adventure|karting|toboggan"]["name"](area.de);
nwr["amenity"~"^(planetarium|cinema|theatre|public_bath)$"]["name"](area.de);
nwr["historic"="castle"]["name"]["tourism"](area.de);
nwr["man_made"="tower"]["tower:type"="observation"]["name"](area.de);
nwr["attraction"="summer_toboggan"](area.de);
nwr["garden:type"="botanical"]["name"](area.de);
nwr["leisure"="playground"]["name"](area.de);
);out tags center;"""

# "out count" comes first for each country: it marks where the next one begins and says how many entries to expect.
QUERY_CAMPING = 'area["ISO3166-1"="%s"]->.a;nwr["tourism"~"^(camp_site|caravan_site)$"](area.a);out count;out tags center;'

# Kind -> name for places without one of their own
KINDS = {
    "zoo": "Tierpark", "park": "Freizeitpark", "bad": "Schwimmbad", "see": "Badestelle", "museum": "Museum", "indoor": "Indoor-Spielplatz",
    "klettern": "Kletteranlage", "minigolf": "Minigolf", "bowling": "Bowling", "eis": "Eisbahn", "escape": "Escape Room", "kino": "Kino", "theater": "Theater",
    "burg": "Burg", "turm": "Aussichtsturm", "stern": "Planetarium", "garten": "Botanischer Garten", "rodeln": "Sommerrodelbahn", "kart": "Kartbahn",
    "spielplatz": "Spielplatz",
}
INDOORS = {"museum", "indoor", "bowling", "escape", "kino", "theater", "stern"}


def overpass(query):
    for number, address in enumerate(OVERPASS):
        try:
            answer = json.loads(fetch(address, form={"data": query}, timeout=200, tries=2))
            # A query that ran out of time comes back as a normal answer with a remark and only part of the data.
            if answer.get("elements") and "error" not in answer.get("remark", ""):
                return answer["elements"]
            raise RuntimeError(answer.get("remark") or "empty answer")
        except Exception:
            if number == len(OVERPASS) - 1:
                raise


def kind(t):
    tourism, leisure, sport, amenity = (t.get(k, "") for k in ("tourism", "leisure", "sport", "amenity"))
    if leisure == "playground":
        return "indoor" if t.get("indoor") == "yes" or t.get("playground") == "indoor" else "spielplatz"
    if leisure in ("indoor_play", "trampoline_park") or "trampoline" in sport and leisure != "pitch":
        return "indoor"
    if tourism in ("zoo", "aquarium"):
        return "zoo"
    if t.get("attraction") == "summer_toboggan" or "toboggan" in sport:
        return "rodeln"
    if tourism == "theme_park":
        return "park"
    if leisure in ("swimming_area", "bathing_place"):
        return "see"
    if leisure in ("water_park", "swimming_pool") or amenity == "public_bath":
        return "bad"
    if leisure == "ice_rink" or "ice_skating" in sport:
        return "eis"
    if "climbing" in sport or leisure == "high_ropes_course":
        return "klettern"
    if "swimming" in sport:
        return "bad"
    if "karting" in sport:
        return "kart"
    if leisure == "miniature_golf":
        return "minigolf"
    if leisure == "bowling_alley":
        return "bowling"
    if leisure == "escape_game":
        return "escape"
    if amenity == "planetarium":
        return "stern"
    if amenity == "cinema":
        return "kino"
    if amenity == "theatre":
        return "theater"
    if t.get("garden:type") == "botanical":
        return "garten"
    if t.get("man_made") == "tower":
        return "turm"
    if t.get("historic") == "castle":
        return "burg"
    if tourism == "museum":
        return "museum"
    return None


def position(element):
    at = element.get("center") or element
    return at.get("lat"), at.get("lon")


def closed(t):
    return t.get("access") in ("private", "no", "permit") or any(k.startswith(("disused", "abandoned", "demolished", "was:")) for k in t) or t.get("opening_hours") in ("closed", "off")


def places(towns):
    result, seen = [], set()
    for element in overpass(QUERY_PLACES):
        t = element["tags"]
        lat, lon = position(element)
        which = kind(t)
        if not which or lat is None or not in_germany(lat, lon) or closed(t):
            continue
        name = plain(t.get("name"), 90) or KINDS[which]
        if which == "bad" and re.search(r"(?i)becken|sprungturm|whirlpool|rutsche$|lehrschwimm|planschb", name):
            continue  # single pools inside a bath
        # The same place is often drawn as a point and as an area.
        key = (name.lower(), which, round(lat, 2), round(lon, 2))
        if key in seen:
            continue
        seen.add(key)
        indoors = which in INDOORS or t.get("indoor") == "yes" or which == "bad" and re.search(r"(?i)hallenbad|therme|schwimmhalle|spaßbad|erlebnisbad", name) or which == "eis" and re.search(r"(?i)halle|arena|zelt", name) or which == "klettern" and re.search(r"(?i)halle|boulder|kletterzentrum", name)
        item = {
            "n": name, "k": which, "y": round(lat, 5), "x": round(lon, 5), "c": towns.nearest(lat, lon),
            "u": link(t.get("website") or t.get("contact:website") or t.get("url")), "h": plain(t.get("opening_hours"), 160),
            "i": 1 if indoors else None, "w": 1 if t.get("wheelchair") == "yes" else None, "g": 1 if t.get("fee") == "no" else None,
        }
        result.append({k: v for k, v in item.items() if v})
    return result


# Letter -> tags of which one must be "yes" (or anything but "no")
EQUIPMENT = {
    "t": ("tents",), "c": ("caravans",), "h": ("cabins", "static_caravans"), "e": ("power_supply",), "s": ("shower",), "w": ("washing_machine",),
    "i": ("internet_access",), "d": ("dog", "dogs"), "r": ("toilets:wheelchair", "wheelchair"), "o": ("sanitary_dump_station",),
    "b": ("swimming_pool",), "k": ("playground",), "f": ("openfire", "bbq"), "v": ("drinking_water", "water_point"),
}


def readable(t):
    """The name in Latin letters if there is one, as most people here cannot read Greek or Cyrillic."""
    name = plain(t.get("name"), 90)
    if name and not re.search(r"[A-Za-z]", name):
        return plain(t.get("name:de") or t.get("int_name") or t.get("name:en"), 90) or name
    return name


def camping_elements(countries):
    """Raw entries of several countries with one request: {country: entries}."""
    groups = []
    for element in overpass("[out:json][timeout:170];" + "".join(QUERY_CAMPING % c for c in countries)):
        if element["type"] == "count":
            groups.append((int(element["tags"]["total"]), []))
        else:
            groups[-1][1].append(element)
    if len(groups) != len(countries) or any(total != len(entries) for total, entries in groups):
        raise RuntimeError(f"incomplete answer for {' '.join(countries)}")
    return {country: entries for country, (_, entries) in zip(countries, groups)}


def camping(country, elements, towns):
    result, seen = [], set()
    for element in elements:
        t = element["tags"]
        lat, lon = position(element)
        van = t["tourism"] == "caravan_site"
        name = readable(t)
        if lat is None or not in_europe(lat, lon) or closed(t) or t.get("group_only") == "yes" or t.get("scout") == "yes" or t.get("permanent_camping") == "only":
            continue
        if not name and (not van or t.get("backcountry") == "yes"):
            continue
        key = ((name or "").lower(), van, round(lat, 2), round(lon, 2))
        if name and key in seen:
            continue
        seen.add(key)
        letters = "".join(letter for letter, keys in EQUIPMENT.items() if any(t.get(k) not in (None, "no") for k in keys))
        stars = re.match(r"[1-5]", t.get("stars", ""))
        item = {
            "n": name or "Wohnmobilstellplatz", "k": "van" if van else "camp", "y": round(lat, 5), "x": round(lon, 5),
            "c": plain(t.get("addr:city"), 60) or towns.nearest(lat, lon), "cc": country, "st": plain(f"{t.get('addr:street', '')} {t.get('addr:housenumber', '')}", 70),
            "u": link(t.get("website") or t.get("contact:website") or t.get("url")), "tel": plain(t.get("phone") or t.get("contact:phone"), 40).split(";")[0],
            "h": plain(t.get("opening_hours"), 120), "o": letters, "p": plain(t.get("charge"), 60), "g": 1 if t.get("fee") == "no" else None,
            "cap": int(t["capacity"]) if re.fullmatch(r"\d{1,4}", t.get("capacity", "")) else None, "str": int(stars[0]) if stars else None,
            "nc": 1 if t.get("backcountry") == "yes" else None,
        }
        result.append({k: v for k, v in item.items() if v})
    return result
