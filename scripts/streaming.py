"""Popular films and series of each streaming service in Germany, from TMDB. Where they run comes from JustWatch.

Services and hand-picked lists are in data/streaming.json. TMDB wants a token (TMDB_TOKEN), which only the
workflow knows. If one service or list fails, its part of the last good state is used.
"""

import json
import os
import re
import unicodedata
import urllib.parse
from concurrent.futures import ThreadPoolExecutor

from common import ROOT, fetch_json, plain

CONFIG = ROOT / "data" / "streaming.json"
API = "https://api.themoviedb.org/3"
FILM, SERIES = "movie", "tv"
KINDS = ((FILM, "movies"), (SERIES, "series"))  # name at TMDB, name in the file


def ask(path, **parameters):
    token = os.environ.get("TMDB_TOKEN")
    if not token:
        raise RuntimeError("TMDB_TOKEN is not set")
    query = urllib.parse.urlencode({k: v for k, v in parameters.items() if v not in (None, "")})
    return fetch_json(f"{API}{path}?{query}", timeout=20, accept="application/json", headers={"Authorization": f"Bearer {token}"})


def same(name):
    """"Disney+" and "Disney Plus" are the same service."""
    name = "".join(c for c in unicodedata.normalize("NFKD", name) if not unicodedata.combining(c))
    return re.sub(r"[^a-z0-9]", "", name.lower().replace("+", "plus"))


def key_of(kind, item):
    return ("m" if kind == FILM else "t") + str(item["id"])


def year_of(kind, item):
    date = item.get("release_date" if kind == FILM else "first_air_date") or ""
    return int(date[:4]) if date[:4].isdigit() else None


def title_of(kind, item):
    names = ("title", "original_title") if kind == FILM else ("name", "original_name")
    rating = item.get("vote_average")
    return {
        "title": plain(item.get(names[0]) or item.get(names[1])) or "?", "year": year_of(kind, item), "type": kind, "poster": item.get("poster_path"),
        "rating": None if rating is None else round(rating, 1), "overview": plain(item.get("overview"), 220), "url": f"https://www.themoviedb.org/{kind}/{item['id']}",
    }


def best_first(items):
    return sorted(items, key=lambda i: (-(i.get("vote_average") or 0), -(i.get("vote_count") or 0)))


class Collector:
    def __init__(self, config, previous=None):
        self.config, self.previous = config, previous or {}
        self.titles, self.services, self.missing = {}, [], []

    def add(self, kind, item):
        key = key_of(kind, item)
        self.titles.setdefault(key, title_of(kind, item))
        return key

    def discover(self, kind, providers, page=1, **more):
        return ask(f"/discover/{kind}", watch_region=self.config["region"], with_watch_providers="|".join(map(str, providers)), with_watch_monetization_types=self.config["monetization"],
                   language=self.config["language"], sort_by="popularity.desc", include_adult="false", page=page, **more)

    def keep_old(self, group, wanted, error):
        """The part of the last good state, or None."""
        old = next((x for x in self.previous.get(group, []) if x["id"] == wanted["id"]), None)
        print(f"::warning::streaming, {wanted['name']}: {error}. " + ("Its last state is used." if old else "Left out."), flush=True)
        if old:
            for key in old["movies"] + old["series"]:
                self.titles.setdefault(key, self.previous["titles"][key])
        return old

    # ---------------------------------------------------------------- services

    def read_services(self):
        """Ids change now and then, so services are found by their names."""
        known = {}
        for kind, _ in KINDS:
            answer = ask(f"/watch/providers/{kind}", watch_region=self.config["region"], language=self.config["language"])
            known[kind] = {same(p["provider_name"]): p for p in answer["results"]}
        fresh = 0
        for service in self.config["services"]:
            found = {kind: [known[kind][same(n)] for n in service["match"] if same(n) in known[kind]] for kind, _ in KINDS}
            providers = [p for kind, _ in KINDS for p in found[kind]]
            entry = {"id": service["id"], "name": service["name"], "logo": providers[0].get("logo_path") if providers else None,
                     "providers": list(dict.fromkeys(p["provider_id"] for p in providers)), "movies": [], "series": []}
            try:
                if not providers:
                    raise RuntimeError("not found at TMDB")
                for kind, name in KINDS:
                    ids = list(dict.fromkeys(p["provider_id"] for p in found[kind]))
                    if ids:
                        entry[name] = [self.add(kind, item) for item in self.discover(kind, ids)["results"][:self.config["perType"]]]
                fresh += 1
            except (OSError, RuntimeError, KeyError, ValueError) as error:
                entry = self.keep_old("services", service, error)
                if not entry:
                    self.missing.append(service["name"])
                    continue
            self.services.append(entry)
        if not fresh:
            raise RuntimeError("no service answered")

    def running_at(self, kind, item):
        """At which of our services: in a subscription, for free or with ads."""
        offers = ask(f"/{kind}/{item['id']}/watch/providers").get("results", {}).get(self.config["region"], {})
        ids = {p["provider_id"] for way in self.config["monetization"].split("|") for p in offers.get(way, [])}
        return [s["id"] for s in self.services if ids.intersection(s["providers"])]

    # ---------------------------------------------------------------- lists across all services

    def read_collections(self):
        result = []
        for wanted in self.config["collections"]:
            try:
                entry = {"id": wanted["id"], "name": wanted["name"], "description": wanted.get("description", ""), "movies": [], "series": [], "available": {}}
                for kind, name in KINDS:
                    for item, where in (self.top if wanted.get("kind") == "top" else self.picked)(wanted, kind):
                        key = self.add(kind, item)
                        entry[name].append(key)
                        entry["available"][key] = where
                if not entry["movies"] and not entry["series"]:
                    raise RuntimeError("nothing runs at the moment")
            except (OSError, RuntimeError, KeyError, ValueError) as error:
                entry = self.keep_old("collections", wanted, error)
            if entry:
                result.append(entry)
        return result

    def top(self, wanted, kind):
        """The best rated among the most popular titles of all services."""
        providers = list(dict.fromkeys(p for s in self.services for p in s["providers"]))
        pool = {}
        for page in range(1, wanted["pool"] + 1):
            answer = self.discover(kind, providers, page, **{"vote_count.gte": wanted.get("minVotes", {}).get(kind), "without_genres": wanted.get("withoutGenres", {}).get(kind)})
            pool.update({item["id"]: item for item in answer["results"]})
            if page >= answer.get("total_pages", 1):
                break
        chosen = []
        for item in best_first(pool.values()):
            if len(chosen) >= self.config["perType"]:
                break
            if where := self.running_at(kind, item):
                chosen.append((item, where))
        return chosen

    def picked(self, wanted, kind):
        """A hand-picked list: what of it runs right now, best rated first."""
        with ThreadPoolExecutor(6) as pool:  # some 250 questions
            answers = list(pool.map(lambda raw: self.look_up(wanted, kind, raw), wanted["titles"].get(kind, [])))
        found = {item["id"]: (item, where) for item, where in filter(None, answers)}
        order = best_first([item for item, _ in found.values()])
        return [found[item["id"]] for item in order][: wanted.get("perType", self.config["perType"])]

    def look_up(self, wanted, kind, raw):
        item = self.search(kind, raw, strict=wanted.get("strictYear", False))
        if not item:
            print(f"::notice::streaming, {wanted['name']}: not found: {raw}", flush=True)
            return None
        where = self.running_at(kind, item)
        if not where:
            return None
        limit = wanted.get("maxFsk")
        if limit is not None and raw not in wanted.get("fskExceptions", []):
            age = self.age_rating(kind, item)
            if age is not None and age > limit:
                print(f"streaming, {wanted['name']}: left out, from {age} years: {raw}", flush=True)
                return None
        return item, where

    def search(self, kind, raw, strict):
        """"Title (year)" at TMDB. The year may be off by one; [strict] refuses everything else."""
        match = re.fullmatch(r"(.*?)\s*\((\d{4})\)", raw.strip())
        name, year = (match[1], int(match[2])) if match else (raw.strip(), None)
        ask_for = lambda **more: ask(f"/search/{kind}", query=name, language=self.config["language"], include_adult="false", **more)["results"]  # noqa: E731
        results = ask_for(**{"year" if kind == FILM else "first_air_date_year": year}) if year else []
        results = results or ask_for()
        near = next((r for r in results if year and abs((year_of(kind, r) or 0) - year) <= 1), None)
        return near or (None if year and strict or not results else results[0])

    def age_rating(self, kind, item):
        """German age rating, the strictest if there are several; None if TMDB has none."""
        answer = ask(f"/movie/{item['id']}/release_dates" if kind == FILM else f"/tv/{item['id']}/content_ratings")
        german = [r for r in answer.get("results", []) if r["iso_3166_1"] == self.config["region"]]
        ratings = [d.get("certification") for r in german for d in r.get("release_dates", [])] + [r.get("rating") for r in german]
        return max((int(r) for r in ratings if r and r.isdigit()), default=None)


def streaming(previous=None):
    config = json.loads(CONFIG.read_text(encoding="utf-8"))
    collector = Collector(config, previous)
    collector.read_services()
    collections = collector.read_collections()
    return {"region": config["region"], "collections": collections, "services": collector.services, "missing": collector.missing, "titles": collector.titles}
