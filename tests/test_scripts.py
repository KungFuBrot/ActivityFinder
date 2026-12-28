"""python -m unittest discover tests"""

import datetime as dt
import json
import sys
import tempfile
import unittest
from pathlib import Path
from unittest import mock

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "scripts"))

import common  # noqa: E402
import events  # noqa: E402
import places  # noqa: E402
import places_index  # noqa: E402
import streaming  # noqa: E402
import update  # noqa: E402

DAY = dt.date(2026, 12, 26)


class Texts(unittest.TestCase):
    def test_plain(self):
        self.assertEqual(common.plain("<p>Kaffee &amp; Kuchen</p><p>Info: a.b@c.de</p>"), "Kaffee & Kuchen Info:")
        self.assertEqual(common.plain("eins zwei drei", 9), "eins …")
        self.assertEqual(common.plain("❄️⛸️ Eislaufen 👨‍👩‍👧 für alle 🎉"), "Eislaufen für alle")
        self.assertEqual(common.plain("Pu\u0308tz & Čevapčići, 5 °C – „ja“, Κάμπινγκ"), "Pütz & Čevapčići, 5 °C – „ja“, Κάμπινγκ")

    def test_link(self):
        self.assertEqual(common.link("http://www.stadt.de/a"), "https://www.stadt.de/a")
        self.assertEqual(common.link("www.stadt.de"), "https://www.stadt.de")
        for bad in ("", None, "javascript:alert(1)", "ftp://a.de", "info@stadt.de", "https://user@stadt.de", "kein link", "https://localhost/"):
            self.assertIsNone(common.link(bad), bad)

    def test_local_time(self):
        self.assertEqual(common.local_time("2026-12-26T18:00:00+00:00").hour, 19)
        self.assertEqual(common.local_time("2026-07-01T18:00:00Z").hour, 20)
        self.assertEqual(common.local_time("2026-03-29T00:59:00Z").hour, 1)
        self.assertEqual(common.local_time("2026-03-29T01:00:00Z").hour, 3)
        self.assertEqual(common.local_time("2026-10-25T01:00:00Z").hour, 2)

    def test_clock(self):
        self.assertEqual(events.clock("15 bis 16 Uhr"), "15:00")
        self.assertEqual(events.clock("19.30 Uhr"), "19:30")
        self.assertIsNone(events.clock("ganztägig"))


class Towns(unittest.TestCase):
    def test_find(self):
        towns = common.Towns()
        middle, edge = towns.find("10115"), towns.find("12587")  # both in Berlin
        self.assertGreater(common.distance_km(middle[:2], edge[:2]), 15)
        self.assertLess(common.distance_km(towns.find("93047")[:2], (49.018, 12.099)), 3)
        self.assertEqual(towns.find("23568")[2], "Lübeck")
        self.assertEqual(towns.find(None, "Regensburg")[2], "Regensburg")
        ambiguous = next(name for name, same in towns.by_name.items() if len(same) > 1)
        self.assertIsNone(towns.find("00000", ambiguous))
        self.assertEqual(towns.nearest(49.015, 12.1), "Regensburg")


class PlacesIndex(unittest.TestCase):
    def test_names(self):
        self.assertEqual([places_index.tidy(n) for n in ("Chemnitz, Sachsen", "Hagenburg Hagenburg", "Bad Düben", "Lübeck")], ["Chemnitz", "Hagenburg", "Bad Düben", "Lübeck"])
        self.assertEqual([places_index.short(n) for n in ("Neustadt (Dosse) u.a.", "Dahme u.a.", "Halle/ Saale", "Lübeck")], ["Neustadt", "Dahme", "Halle", "Lübeck"])


class Events(unittest.TestCase):
    def setUp(self):
        patch = mock.patch.object(events, "today", lambda: DAY)
        patch.start()
        self.addCleanup(patch.stop)

    def make(self, name="Konzert im Park", **more):
        return events.event("k", name, **{"lat": 50.9, "lon": 6.9, "dates": ["2026-12-27T20:00"], **more})

    def test_window(self):
        self.assertEqual(self.make(dates=["2026-12-25", "2026-12-28", "2026-12-27", "2027-05-01"])["d"], ["2026-12-27", "2026-12-28"])
        self.assertIsNone(self.make(dates=["2026-12-25"]))
        self.assertIsNone(self.make(span=(dt.date(2026, 1, 1), dt.date(2026, 12, 25))))
        self.assertEqual(self.make(span=(dt.date(2026, 1, 1), DAY))["r"], ["2026-01-01", "2026-12-26"])

    def test_outside_germany(self):
        self.assertIsNone(self.make(lat=0, lon=0))
        self.assertIsNone(self.make(lat=None, lon=None))

    def test_category(self):
        for name, wanted in {
            "Weihnachtsmarkt am Dom": "feste", "Orgelkonzert": "musik", "Lesung mit Autorin": "buehne", "Silvesterlauf": "feste", "Yoga am Morgen": "sport",
            "Vogelkundliche Führung": "natur", "Ausstellung: Farben": "kunst", "Weinprobe": "essen", "Excel-Kurs": "kurse", "Spieleabend": "sonst",
            "Prunksitzung": "feste", "Manifest der Ideen": "sonst", "Fußballturnier": "sport",
        }.items():
            self.assertEqual(events.category([], name), wanted, name)
        # The clear word of the source counts more than the title, a vague one less.
        self.assertEqual(events.category(["Konzert"], "Führung durch die Nacht"), "musik")
        self.assertEqual(events.category(["Freizeit, Sport"], "Lesung am Kamin"), "buehne")

    def test_family(self):
        def family(name, **more):
            return "f" in self.make(name, **more)

        for name in ("Kindertheater Muffin", "Bilderbuchkino", "Basteln für alle", "Der Maulwurf (ab 3)", "Familienführung", "Zirkus Traber"):
            self.assertTrue(family(name), name)
        for name in ("Vortrag Kinderwunsch", "Familienforschung am Abend", "Hochzeiten aus den Familienalben", "Lesung ab 18 Jahren", "Senioren und Kinder"):
            self.assertFalse(family(name), name)
        self.assertTrue(family("Burgfest", text="Ein Tag für die ganze Familie"))
        self.assertFalse(family("Krimilesung", text="Die Kinder des Opfers schweigen"))

    def test_nothing_to_go_out_for(self):
        for name in ("Sprechstunde Digitallotsen", "Gottesdienst", "Blutspende in Rhaunen", "Konzert abgesagt!", "Sitzung des Bauausschusses"):
            self.assertIsNone(self.make(name), name)
        for name in ("Prunksitzung in Maggad", "Kriminaldinner: Blutbad im Gemeinderat"):
            self.assertIsNotNone(self.make(name), name)

    def test_same_event_becomes_one(self):
        def reader(_):
            yield self.make("Vorlesen", dates=["2026-12-29T10:00"], venue="Bücherei")
            yield self.make("Vorlesen", dates=["2026-12-28T10:00"], venue="Bücherei")
            yield None
            yield self.make("Vorlesen", venue="Museum")

        with mock.patch.dict(events.READERS, {"k": reader}):
            found = events.read("k", None)
        self.assertEqual([e["d"] for e in found], [["2026-12-28T10:00", "2026-12-29T10:00"], ["2026-12-27T20:00"]])

    def test_doubles_of_other_sources(self):
        first, near = self.make(), self.make()
        near["s"] = "ne"
        far = {**near, "y": 53.0}
        self.assertEqual(events.without_doubles([first, near, far]), [first, far])


class Places(unittest.TestCase):
    def test_kind(self):
        for tags, wanted in (
            ({"leisure": "sports_centre", "sport": "swimming"}, "bad"), ({"leisure": "sports_centre", "sport": "climbing;swimming"}, "klettern"),
            ({"leisure": "playground"}, "spielplatz"), ({"leisure": "playground", "indoor": "yes"}, "indoor"), ({"tourism": "zoo"}, "zoo"),
            ({"historic": "castle", "tourism": "museum"}, "burg"), ({"shop": "bakery"}, None),
        ):
            self.assertEqual(places.kind(tags), wanted, tags)

    def test_camping(self):
        answer = [
            {"type": "node", "lat": 48, "lon": 12, "tags": {"tourism": "camp_site", "name": "Am See", "tents": "yes", "dog": "no", "power_supply": "cee", "capacity": "80", "stars": "4"}},
            {"type": "way", "center": {"lat": 48.001, "lon": 12.001}, "tags": {"tourism": "camp_site", "name": "Am See"}},
            {"type": "node", "lat": 49, "lon": 12, "tags": {"tourism": "camp_site"}},
            {"type": "node", "lat": 49, "lon": 12, "tags": {"tourism": "caravan_site"}},
            {"type": "node", "lat": 50, "lon": 12, "tags": {"tourism": "camp_site", "name": "Privat", "access": "private"}},
        ]
        found = places.camping("DE", answer, mock.Mock(nearest=lambda *_: "Ort"))
        self.assertEqual([c["n"] for c in found], ["Am See", "Wohnmobilstellplatz"])
        self.assertEqual((found[0]["o"], found[0]["cap"], found[0]["str"], found[0]["cc"]), ("te", 80, 4, "DE"))

    def test_camping_names_are_readable(self):
        self.assertEqual(places.readable({"name": "Κάμπινγκ Δελφοί", "name:en": "Camping Delphi"}), "Camping Delphi")
        self.assertEqual(places.readable({"name": "Κάμπινγκ"}), "Κάμπινγκ")
        self.assertEqual(places.readable({"name": "Kamp Šimuni", "name:en": "Camp"}), "Kamp Šimuni")

    def test_camping_of_several_countries(self):
        def count(n):
            return {"type": "count", "tags": {"total": str(n)}}

        a, b = {"type": "node", "id": 1}, {"type": "node", "id": 2}
        with mock.patch.object(places, "overpass", lambda _: [count(1), a, count(0), count(1), b]):
            self.assertEqual(places.camping_elements(["IT", "SM", "ES"]), {"IT": [a], "SM": [], "ES": [b]})
            self.assertRaises(RuntimeError, places.camping_elements, ["IT", "SM"])
        with mock.patch.object(places, "overpass", lambda _: [count(2), a]):
            self.assertRaises(RuntimeError, places.camping_elements, ["IT"])


class Update(unittest.TestCase):
    def setUp(self):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        for target, value in ((update, "BUILD"), (update, "today")):
            patch = mock.patch.object(target, value, Path(folder.name) if value == "BUILD" else lambda: DAY)
            patch.start()
            self.addCleanup(patch.stop)
        for name in ("print", "traceback"):
            patch = mock.patch.object(update, name, mock.Mock(), create=True)
            patch.start()
            self.addCleanup(patch.stop)

    def test_failed_source_keeps_its_last_state(self):
        good = [{"n": "a"}] * 3
        self.assertEqual(update.collect("k", lambda: good, smallest=2), (good, "2026-12-26", True))
        self.assertEqual(update.collect("k", lambda: [], smallest=2), (good, "2026-12-26", False))
        self.assertEqual(update.collect("k", lambda: 1 / 0, smallest=2)[0], good)
        with mock.patch.object(update, "today", lambda: DAY + dt.timedelta(days=30)):
            self.assertEqual(update.collect("k", lambda: 1 / 0, smallest=2), ([], None, False))

    def test_tiles(self):
        with tempfile.TemporaryDirectory() as folder:
            old = Path(folder) / "1_1.json"
            old.write_text("{}")
            self.assertEqual(common.write_tiles(Path(folder), [{"y": 48.9, "x": 11.2}, {"y": 48.1, "x": 11.9}, {"y": 50, "x": 7}], "now"), ["48_11", "50_7"])
            self.assertFalse(old.exists())
            self.assertEqual(len(json.loads((Path(folder) / "48_11.json").read_text())["items"]), 2)
            self.assertEqual(common.write_tiles(Path(folder), [{"y": 49.9, "x": -0.1}, {"y": 48, "x": -2}, {"y": 50, "x": 1.9}], "now", 2), ["48_-2", "50_0"])


@unittest.skipUnless((ROOT / "public" / "data" / "index.json").exists(), "no data yet: run scripts/update.py")
class Streaming(unittest.TestCase):
    CONFIG = {
        "region": "DE", "language": "de-DE", "perType": 2, "monetization": "flatrate|free|ads",
        "services": [{"id": "disney", "name": "Disney+", "match": ["Disney+"]}, {"id": "arte", "name": "arte", "match": ["Arte"]}, {"id": "wow", "name": "WOW", "match": ["WOW"]}],
        "collections": [
            {"id": "top", "kind": "top", "name": "Aktuell top", "pool": 2, "minVotes": {"movie": 300}},
            {"id": "kinder", "name": "Kinder ab 4", "strictYear": True, "maxFsk": 0, "fskExceptions": ["Pocoyo (2005)"], "titles": {"movie": ["Zog (2018)", "Falsches Jahr (1990)", "Ab 12 (2020)"], "tv": ["Pocoyo (2005)"]}},
        ],
    }
    FILMS = {
        1: ("Zog", "2018-12-25", 7.26, 1, [], "0"), 2: ("Ab 12", "2020-01-01", 9.0, 1, [], "12"), 3: ("Großer Film", "2026-01-01", 8.0, 900, [], None),
        4: ("Falsches Jahr", "2019-01-01", 9.9, 1, [], None), 5: ("Nur zum Kaufen", "2026-01-01", 9.5, 800, None, None),
    }

    def setUp(self):
        self.broken = set()

    def ask(self, path, **more):
        """TMDB in small. Films 1 to 5 run at Disney Plus (id 337), the last one only for sale."""
        if any(b in path + str(more.get("with_watch_providers")) for b in self.broken):
            raise OSError("no answer")
        film = lambda i: {"id": i, "title": self.FILMS[i][0], "release_date": self.FILMS[i][1], "vote_average": self.FILMS[i][2], "vote_count": self.FILMS[i][3], "overview": "🎬 Worum <b>es</b> geht."}  # noqa: E731
        pocoyo = {"id": 9, "name": "Pocoyo", "first_air_date": "2005-01-07", "vote_average": 7.0}
        if path.startswith("/watch/providers"):
            return {"results": [{"provider_id": 337, "provider_name": "Disney Plus", "logo_path": "/d.jpg"}, {"provider_id": 234, "provider_name": "Arte"}]}
        if path.startswith("/discover"):
            return {"results": [film(5), film(3), film(1), film(2)] if path.endswith("movie") else [pocoyo], "total_pages": 1}
        if path == "/search/movie":
            return {"results": [film(i) for i, f in self.FILMS.items() if f[0] == more["query"] and str(more.get("year", ""))[:4] in ("", f[1][:4])]}
        if path == "/search/tv":
            return {"results": [pocoyo]}
        if path.endswith("/watch/providers"):
            return {"results": {"DE": {"buy" if path == "/movie/5/watch/providers" else "flatrate": [{"provider_id": 337}]}}}
        if path.endswith("/release_dates"):
            rating = self.FILMS[int(path.split("/")[2])][5]
            return {"results": [{"iso_3166_1": "US", "release_dates": [{"certification": "PG"}]}, {"iso_3166_1": "DE", "release_dates": [{"certification": rating or ""}]}]}
        return {"results": [{"iso_3166_1": "DE", "rating": "6"}]}

    def collect(self, previous=None):
        with tempfile.TemporaryDirectory() as folder:
            file = Path(folder) / "streaming.json"
            file.write_text(json.dumps(self.CONFIG), encoding="utf-8")
            with mock.patch.object(streaming, "CONFIG", file), mock.patch.object(streaming, "ask", self.ask), mock.patch("builtins.print"):
                return streaming.streaming(previous)

    def test_services_and_lists(self):
        data = self.collect()
        self.assertEqual([(s["id"], s["providers"], s["movies"]) for s in data["services"]], [("disney", [337], ["m5", "m3"]), ("arte", [234], ["m5", "m3"])])
        self.assertEqual(data["missing"], ["WOW"])
        top, kids = data["collections"]
        self.assertEqual(top["movies"], ["m2", "m3"])  # best rated first, without the one that is only for sale
        self.assertEqual(top["available"]["m3"], ["disney"])
        self.assertEqual((kids["movies"], kids["series"]), (["m1"], ["t9"]))  # wrong year and age 12 left out, the exception kept
        self.assertEqual(data["titles"]["m1"], {"title": "Zog", "year": 2018, "type": "movie", "poster": None, "rating": 7.3, "overview": "Worum es geht.", "url": "https://www.themoviedb.org/movie/1"})
        for group in data["services"] + data["collections"]:
            self.assertLessEqual({*group["movies"], *group["series"]}, set(data["titles"]))

    def test_a_failing_service_keeps_its_last_state(self):
        before = self.collect()
        self.broken = {"234"}  # Arte, and with it the list that asks for all services
        after = self.collect(before)
        self.assertEqual(after["services"][1], before["services"][1])
        self.assertEqual(after["collections"][0], before["collections"][0])
        self.assertEqual(self.collect()["missing"], ["arte", "WOW"])

    def test_no_service_at_all_stops(self):
        self.broken = {"/discover"}
        with self.assertRaises(RuntimeError):
            self.collect()

    def test_without_a_token_nothing_is_asked(self):
        with mock.patch.dict("os.environ", clear=True), mock.patch.object(streaming, "fetch_json") as fetch, self.assertRaisesRegex(RuntimeError, "TMDB_TOKEN"):
            streaming.ask("/x")
        fetch.assert_not_called()

    def test_the_lists_in_use(self):
        config = json.loads(streaming.CONFIG.read_text(encoding="utf-8"))
        self.assertEqual([c["id"] for c in config["collections"]], ["top", "cosy", "kinder"])  # known to the app
        kids = config["collections"][2]
        self.assertEqual(kids["maxFsk"], 0)
        self.assertLessEqual(set(kids["fskExceptions"]), {t for list_ in kids["titles"].values() for t in list_})


class Data(unittest.TestCase):
    """What was collected must be fit for the app."""

    @classmethod
    def setUpClass(cls):
        cls.folder = ROOT / "public" / "data"
        cls.index = json.loads((cls.folder / "index.json").read_text(encoding="utf-8"))
        cls.items = {kind: [i for f in (cls.folder / kind).glob("*.json") for i in json.loads(f.read_text(encoding="utf-8"))["items"]] for kind in ("events", "places", "camping")}
        cls.names = json.loads((cls.folder / "camping_names.json").read_text(encoding="utf-8"))["items"]

    def test_index_names_every_tile(self):
        for kind in ("events", "places", "camping"):
            self.assertEqual(sorted(f.stem for f in (self.folder / kind).glob("*.json")), self.index["tiles"][kind])

    def test_amounts(self):
        self.assertGreater(len(self.items["events"]), 1000)
        self.assertGreater(len(self.items["places"]), 30000)
        self.assertGreater(len(self.items["camping"]), 45000)
        self.assertEqual(len(self.items["camping"]), len(self.names))
        countries = {c["cc"] for c in self.items["camping"]}
        self.assertLessEqual({"DE", "FR", "IT", "ES", "NL", "HR", "GB", "SE", "NO", "DK", "AT", "CH", "PL", "GR", "PT"}, countries)

    def test_streaming(self):
        file = self.folder / "streaming.json"
        if not file.exists():
            self.skipTest("needs TMDB_TOKEN")
        data = json.loads(file.read_text(encoding="utf-8"))
        self.assertGreater(len(data["services"]), 4)
        for group in data["services"] + data["collections"]:
            self.assertLessEqual({*group["movies"], *group["series"]}, set(data["titles"]), group["id"])
        self.assertTrue(all(t["url"].startswith("https://www.themoviedb.org/") for t in data["titles"].values()))

    def test_fields(self):
        for item in self.items["events"]:
            self.assertIn(item["k"], events.CATEGORIES)
            self.assertIn(item["s"], events.SOURCES)
            self.assertTrue(("d" in item) != ("r" in item), item)
            for day in item.get("d", []):
                self.assertRegex(day, r"^\d{4}-\d\d-\d\d(T\d\d:\d\d)?$")
        for item in self.items["places"]:
            self.assertIn(item["k"], places.KINDS)
        for item in (i for group in self.items.values() for i in group):
            self.assertTrue(item["n"].strip())
            self.assertTrue((common.in_europe if "cc" in item else common.in_germany)(item["y"], item["x"]), item)
            self.assertTrue(item.get("u", "https://").startswith("https://"), item)
            self.assertNotIn("<", item.get("b", "").replace("< ", ""), item)


if __name__ == "__main__":
    unittest.main()
