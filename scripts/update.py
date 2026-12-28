"""Collects everything the app shows and writes it to public/data.

    python scripts/update.py              all sources
    python scripts/update.py by k         only these sources, the others from the last run; streaming needs TMDB_TOKEN
    python scripts/update.py --raw DIR    keeps the answers of the sources in DIR and uses them again

Every source is saved on its own in build/. If one fails, its last good state is used, as long as it is not too old.
"""

import datetime as dt
import json
import sys
import time
import traceback
from concurrent.futures import ThreadPoolExecutor

import common
from common import COUNTRIES, OUT, ROOT, EuropeanTowns, Towns, today, write, write_tiles
from events import CATEGORIES, READERS, SOURCES, read, without_doubles
from places import camping, camping_elements, places
from streaming import streaming

BUILD = ROOT / "build"
KEEP_DAYS = 14  # how long the last good state of a failed source is still used
MAP_DAYS = 6  # places from OpenStreetMap are only asked for once a week
CAMPING_TILE = 2  # degrees; larger than for events, because people search in a wider radius


def saved(name):
    try:
        return json.loads((BUILD / f"{name}.json").read_text(encoding="utf-8"))
    except (OSError, ValueError):
        return None


def age(state):
    return (today() - dt.date.fromisoformat(state["day"])).days


def collect(name, reader, *, smallest, fresh_for=0):
    """Runs one reader. Returns its items, their date and whether it worked."""
    old = saved(name)
    if old and fresh_for and age(old) < fresh_for:
        return old["items"], old["day"], True
    begun = time.monotonic()
    try:
        items = reader()
        if len(items) < smallest:
            raise RuntimeError(f"only {len(items)} entries, expected at least {smallest}")
        write(BUILD / f"{name}.json", {"day": today().isoformat(), "items": items})
        print(f"{name:8} {len(items):6} entries, {time.monotonic() - begun:.0f} s", flush=True)
        return items, today().isoformat(), True
    except Exception as error:  # one broken source must not stop the others
        usable = old if old and age(old) <= KEEP_DAYS else None
        print(f"::warning::{name}: {type(error).__name__}: {error}. " + (f"State of {usable['day']} is used." if usable else "Left out."), flush=True)
        traceback.print_exc()
        return (usable["items"], usable["day"], False) if usable else ([], None, False)


# Fewer entries than this mean that something is wrong with a source, not that nothing is going on.
SMALLEST = {"by": 500, "be": 300, "sh": 500, "rp": 40, "k": 20, "ne": 20, "in": 20, "ka": 20, "li": 0}


# Countries asked for together. Many small requests would make the map service slow us down.
CAMPING_TOGETHER = (["DE"], ["FR", "MC"], ["GB", "IM", "JE", "GG"], ["IT", "ES", "PT", "AD", "SM", "GI"], ["NL", "BE", "LU", "DK", "FO"], ["SE", "NO", "FI", "IS"])


def camp_sites():
    """Camp sites of all countries, each saved on its own. A country that suddenly has far fewer keeps its last state."""
    towns = EuropeanTowns()
    batches = [*CAMPING_TOGETHER, [c for c in COUNTRIES if not any(c in batch for batch in CAMPING_TOGETHER)]]
    states = []
    for batch in batches:
        answer = {}

        def read_one(country):
            if not answer:
                answer.update(camping_elements(batch))
            return camping(country, answer[country], towns)

        for country in batch:
            old = saved(f"camping_{country}")
            smallest = int(len(old["items"]) * 0.7) if old else 0
            states.append(collect(f"camping_{country}", lambda: read_one(country), smallest=smallest, fresh_for=MAP_DAYS))
    return [i for items, _, _ in states for i in items], min((day for _, day, _ in states if day), default=None), all(ok for _, _, ok in states)


def films():
    """The charts as the only entry of a list. A service that fails keeps its part of the last state."""
    old = saved("streaming")
    return [streaming(old["items"][0] if old and age(old) <= KEEP_DAYS else None)]


def names_of(camps):
    """What the search by name and its filters need, as rows without field names: one file for all of Europe."""
    return [[c["n"], int(c["k"] == "van"), round(c["y"], 4), round(c["x"], 4), c.get("c", ""), c["cc"], c.get("o", ""), c.get("g", 0), c.get("str", 0), c.get("nc", 0)] for c in camps]


def main():
    arguments = sys.argv[1:]
    if "--raw" in arguments:
        at = arguments.index("--raw")
        common.raw_folder = arguments[at + 1]
        del arguments[at : at + 2]
    towns = Towns()
    jobs = {key: (lambda key=key: read(key, towns)) for key in READERS}
    with ThreadPoolExecutor(6) as pool:
        waiting = {key: pool.submit(collect, key, job, smallest=SMALLEST[key], fresh_for=99 if arguments and key not in arguments else 0) for key, job in jobs.items()}
        charts = pool.submit(collect, "streaming", films, smallest=1, fresh_for=99 if arguments and "streaming" not in arguments else 0)
        # One after the other: the map service allows only few questions at a time.
        maps = pool.submit(lambda: (collect("places", lambda: places(towns), smallest=10000, fresh_for=MAP_DAYS), camp_sites()))
        states = {key: job.result() for key, job in waiting.items()}
        states["places"], states["camping"] = maps.result()
        states["streaming"] = charts.result()

    stamp = dt.datetime.now(dt.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")
    # Older states may contain days that are over.
    first = today().isoformat()
    events = []
    for key in READERS:
        for item in states[key][0]:
            if "d" in item:
                item["d"] = [d for d in item["d"] if d[:10] >= first]
            if item.get("d") or item.get("r", ["", ""])[1] >= first:
                events.append(item)
    events = without_doubles(events)
    events.sort(key=lambda e: ((e.get("d") or [e["r"][1]])[0], e["n"]))
    tiles = {"events": write_tiles(OUT / "events", events, stamp), "places": write_tiles(OUT / "places", states["places"][0], stamp)}
    tiles["camping"] = write_tiles(OUT / "camping", states["camping"][0], stamp, CAMPING_TILE)
    write(OUT / "camping_names.json", {"schema_version": 1, "generated_at": stamp, "items": names_of(states["camping"][0])})
    for charts in states["streaming"][0]:  # none if the very first run failed
        write(OUT / "streaming.json", {"schema_version": 1, "generated": states["streaming"][1], **charts})
    count = {key: sum(1 for e in events if e["s"] == key) for key in READERS}
    write(OUT / "index.json", {
        "schema_version": 1, "generated_at": stamp, "tiles": tiles, "categories": CATEGORIES,
        "sources": {key: {"name": name, "url": url, "licence": licence, "day": states[key][1], "count": count[key]} for key, (name, url, licence) in SOURCES.items()},
        "places_day": states["places"][1], "camping_day": states["camping"][1],
    })
    print(f"{len(events)} events in {len(tiles['events'])} tiles, {len(states['places'][0])} places in {len(tiles['places'])} tiles, {len(states['camping'][0])} camp sites")
    return 0 if all(ok for _, _, ok in states.values()) else 1


if __name__ == "__main__":
    sys.exit(main())
