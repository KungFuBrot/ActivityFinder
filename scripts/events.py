"""Events from open sources, brought into one form.

An event has these fields; the short names keep the files small:
  n name, k category, y/x latitude and longitude, a 1 if the position is only the middle of the town,
  l venue, c town, s source, q licence and author if they differ from the source's, u address, b short text,
  f 1 for families, g 1 if free of charge,
  d dates ("2026-12-27" or "2026-12-27T15:00") or r [first day, last day] for something that is open all the time.
"""

import datetime as dt
import gzip
import json
import re
import urllib.parse
import xml.etree.ElementTree as ET
from concurrent.futures import ThreadPoolExecutor

from common import ROOT, distance_km, fetch, fetch_json, in_germany, link, local_time, plain, today

DAYS = 60  # how far to look ahead
MAX_DATES = 40  # dates kept per event
BLURB = 320

SOURCES = {
    "by": ("BayernCloud Tourismus", "https://bayerncloud.digital/", "CC BY-SA 4.0"),
    "be": ("kulturdaten.berlin", "https://www.kulturdaten.berlin/", "zur Nachnutzung geöffnet, ohne benannte Lizenz"),
    "sh": ("Touristische Landesdatenbank Schleswig-Holstein", "https://opendata.schleswig-holstein.de/dataset/veranstaltungen", "CC BY-SA"),
    "rp": ("rlpDirekt, Open Data Rheinland-Pfalz", "https://www.rlpdirekt.de/", "dl-de/zero-2-0"),
    "k": ("Stadt Köln", "https://www.offenedaten-koeln.de/", "dl-de/zero-2-0"),
    "ne": ("Stadt Neuss", "https://opendata.rhein-kreis-neuss.de/", "CC BY 4.0"),
    "in": ("Stadt Ingolstadt", "https://ingolstadt.live/", "CC BY 4.0"),
    "ka": ("Stadt Karlsruhe", "https://kalender.karlsruhe.de/", "CC0"),
    "li": ("OpenLigaDB", "https://www.openligadb.de/", "ODbL"),
}

# ---------------------------------------------------------------- categories

CATEGORIES = ("musik", "buehne", "kunst", "feste", "sport", "natur", "kurse", "essen", "sonst")

# Tried in this order on the words the source uses for its own categories, then on the title.
WORDS = [
    ("feste", r"weihnachtsm|adventsm|christkindl|flohm|trödel|jahrmarkt|\bmarkt\b|märkte|markttag|wochenmarkt|kirmes|kirchweih|\bdult\b|fasching|[kc]arneval|fastnacht|brauchtum|silvester|feuerwerk|(?<!mani)(?<!wetter)fest(?:e|es|ival|ivals)?\b|umzug|(?:prunk|kappen|weiber|herren|fremden|kinder)sitzung|rathaussturm|kostümball|neujahrsempfang"),
    ("musik", r"konzert|concert|musik|jazz|orchester|\bchor\b|chöre|\borgel|philharmon|\bband\b|singen|gesänge|sänger|rock\b|\bpop\b|blues|party|disco|\bdj\b|clubbing|klassik|symphon|sinfon|gospel|tribute|revival|gitarre|piano|klavier|liederabend|harmonists|quartett|\blive\b"),
    ("buehne", r"theater|kabarett|comedy|musical|\boper|ballett|zirkus|circus|varieté|kleinkunst|bühne|aufführung|kino|\bfilm|lesung|literatur|märchen|puppen|kasperl|show\b|zauber|poetry|humor|nussknacker|schwanensee|vorlese|erzählzeit|geschichtenzeit|buchpräsentation|buchvorstellung|leseclub"),
    ("sport", r"sport|\blauf\b|silvesterlauf|marathon|turnier|fu(?:ß|ss)ball|handball|volleyball|basketball|eishockey|tennis|yoga|pilates|gymnastik|fitness|radtour|mountainbike|schwimm|\bski|skifahren|langlauf|rodel|klettern|skaten|eislauf|bundesliga|walking|qi ?gong|tai ?chi|wettkampf|meisterschaft|tanzen\b|zumba"),
    ("natur", r"wander|führung|exkursion|naturerleb|naturkund|spaziergang|spaziergäng|rundgang|\btour\b|ausflug|ausflüge|schifffahrt|rundfahrt|\bwatt|vogel|kräuter|outdoor|natur\b|alpaka|sternwarte|planetarium|leuchtturm"),
    ("kunst", r"ausstellung|museum|galerie|vernissage|\bkunst|atelier|exhibition"),
    ("essen", r"kulinar|brunch|frühstück|verkostung|\bwein|bierprobe|tasting|dinner|menü|kochkurs|genuss|schlemmer|essen (?:&|und) trinken|gastronom|heringsessen"),
    ("kurse", r"kurs|workshop|seminar|vortrag|vorträge|bildung|volkshochschule|\bvhs\b|diskussion|tagung|kongress|messe\b|kreativ|basteln|malen|nähen|stricken|sprachcaf|deutsch sprechen|dialog in deutsch|computer|coding|makerspace|lernen|training"),
]
WORDS = [(key, re.compile(pattern, re.I)) for key, pattern in WORDS]

# Collective names of the sources that say too little; the title is asked first.
VAGUE = {
    "Freizeit, Sport", "Kunst, Kultur", "Kunst & Kultur", "Konferenzen, Messen", "Bildung, Schule", "Kinder, Jugendliche", "Gesundheit, Umwelt",
    "Lesungen, Vorträge", "Infoveranstaltungen", "Feste, Events", "Feste & Märkte", "Kultur", "Kulturelle Bildung", "Outdoor", "Kreativ", "Messen, Tagungen & Kongresse",
    "Führungen & Besichtigungen", "Kurse, Workshops & Vorträge", "Ausflüge & Führungen", "Tradition & Brauchtum", "Aufführungen", "Allgemein", "Bildung",
}

FAMILY = re.compile(
    r"kinder(?!wunsch|los|arzt|schutz|geld|armut|hospiz)|\bkids?\b|famili(?!enforsch|enrecht|engeld|ennam|enstell|enaufst|enkundl|enalb|engesch|enunter)"
    r"|\bab (?:[2-9]|1[0-2]) ?(?:j\.|jahren?\b)|\(ab (?:[2-9]|1[0-2])\)|puppen(?:theater|spiel|bühne)|kasperl?e?\b|kasperle?theater|märchen"
    r"|bilderbuch|vorlese|krabbel|eltern-kind|basteln|ferien(?:programm|spaß|pass)|laternen|nikolaus|zirkus|circus|zauber(?:er|show)|lego|spielfest|kamishibai|schnitzeljagd",
    re.I,
)
# In the description these words must be meant for the visitors, not be part of the story.
FAMILY_TEXT = re.compile(
    r"für (?:die ganze |alle )?(?:famili|kinder)|für (?:groß und klein|jung und alt)|kinder ab \d|ab (?:[3-9]|1[0-2]) jahren|(?:eltern|familien|großeltern) (?:mit|und) (?:ihren? )?kinder"
    r"|kinderprogramm|kinderschminken|familienfreundlich|kinderkarussell|hüpfburg",
    re.I,
)
NOT_FAMILY = re.compile(r"erwachsenen?bildung|nur für erwachsene|\bab 1[68]\b|selbsthilfe|trauer|elternabend|scheidung|demenz|nicht für kinder|senioren", re.I)

# Offices, councils and services in church are in many calendars but are nothing to go out for.
NOT_LEISURE = re.compile(
    r"sprechstunde|sprechtag|beratung(?!sfrei)|ausschuss|(?:rats|öffentliche |vorstands)sitzung|sitzung de[sr] |bezirksverordneten|selbsthilfe|blutspende"
    r"|rentenvers|gottesdienst|andacht|heilige messe|eucharistie|rosenkranz|beichte|vesper\b|trauercaf|trauergruppe|abgesagt|fällt aus|entfällt"
    r"|schreibbüro|digital-zebra|handy-problem|smartphone|behandlungen|kirchenglocken|probe des|elternabend|hausbesuche|jobcaf|berufsinfo|infostand"
    r"|(?:stammtisch|grünen|spd|cdu|csu|afd|fdp|linke)\b.*\b(?:stammtisch|grünen|spd|cdu|csu|afd|fdp|linke)\b",
    re.I,
)
FREE = re.compile(r"eintritt (?:ist )?frei|kostenlos|kostenfrei|freier eintritt|eintritt: frei", re.I)


def category(tags, title):
    clear, vague = [t for t in tags if t not in VAGUE], [t for t in tags if t in VAGUE]
    for text in (" · ".join(clear), title, " · ".join(vague)):
        for key, words in WORDS:
            if words.search(text):
                return key
    return "sonst"


def event(source, name, *, lat, lon, dates=(), span=None, tags=(), kind=None, approx=False, venue="", city="", url=None,
          text="", family=None, free=None, credit=None):
    """One event in the common form, or None if it lies outside the window or is nothing for this app."""
    name = plain(name, 140)
    if not name or lat is None or not in_germany(lat, lon) or NOT_LEISURE.search(name):
        return None
    first, last = today(), today() + dt.timedelta(days=DAYS)
    result = {"n": name, "k": kind or category(tags, name), "y": round(lat, 5), "x": round(lon, 5), "s": source}
    if span:
        start, end = max(span[0], first), min(span[1], last)
        if start > end:
            return None
        if span[0] == span[1]:
            result["d"] = [span[0].isoformat()]
        else:
            result["r"] = [span[0].isoformat(), span[1].isoformat()]
    else:
        kept = sorted({d for d in dates if first.isoformat() <= d[:10] <= last.isoformat()})[:MAX_DATES]
        if not kept:
            return None
        result["d"] = kept
    text = plain(text)
    words = f"{name} {' '.join(tags)}"
    if NOT_FAMILY.search(name):
        family = False
    elif family is None:
        family = bool(FAMILY.search(words) or FAMILY_TEXT.search(text) and not NOT_FAMILY.search(text))
    if free is None:
        free = bool(FREE.search(text))
    venue = plain(venue, 80)
    result.update({
        "a": 1 if approx else None, "l": venue if venue != city else None, "c": plain(city, 60), "u": link(url), "q": credit,
        "b": plain(text, BLURB), "f": 1 if family else None, "g": 1 if free else None,
    })
    return {k: v for k, v in result.items() if v}


def located(towns, point, code, city):
    """Latitude, longitude and whether that is only the middle of the town. Some sources write 0/0 for "unknown"."""
    lat, lon = point.get("latitude"), point.get("longitude")
    if lat is not None and lon is not None and in_germany(float(lat), float(lon)):
        return float(lat), float(lon), False
    found = towns.find(code, city)
    return (found[0], found[1], True) if found else (None, None, True)


def stamp(day, time=None):
    """Date and time as text. Midnight stands for "no time given" in all sources."""
    time = (time or "")[:5]
    return f"{day}T{time}" if re.match(r"\d\d:\d\d$", time) and time != "00:00" else str(day)


def clock(text):
    """ "15 bis 16 Uhr", "19.30 Uhr" -> "15:00", "19:30" """
    match = re.search(r"\b(\d{1,2})(?:[.:](\d\d))?(?=\s*(?:Uhr|bis|-|–))", text or "")
    return f"{int(match[1]):02d}:{match[2] or '00'}" if match and int(match[1]) < 24 else None


# ---------------------------------------------------------------- sources


def bavaria(towns):
    graph = json.loads(fetch("https://data.bayerncloud.digital/dcat/36a736f7-9e2d-4be5-b0f0-45ada2ff7013.jsonld"))["@graph"]
    by_id = {x["@id"]: x for x in graph}
    first = today()

    def names(item, scheme):
        for ref in item.get("dc:classification", []):
            concept = by_id.get(ref["@id"], {})
            parent = concept.get("skos:inScheme") or {}
            if (by_id.get(parent.get("@id"), parent).get("skos:prefLabel")) == scheme:
                yield concept.get("skos:prefLabel") or ""

    def days(schedule):
        """All dates of a schedule inside the window."""
        begin, end = schedule.get("startDate"), schedule.get("endDate") or schedule.get("startDate")
        if not begin:
            return
        begin, end = dt.date.fromisoformat(begin[:10]), dt.date.fromisoformat(end[:10])
        repeat, weekdays = schedule.get("repeatFrequency"), {str(d).rsplit("/", 1)[-1] for d in schedule.get("byDay") or []}
        except_days = {str(d)[:10] for d in schedule.get("exceptDate") or []}
        day, step = max(begin, first), dt.timedelta(days=1)
        while day <= min(end, first + dt.timedelta(days=DAYS)):
            fits = begin == end or not weekdays or day.strftime("%A") in weekdays
            if repeat == "P1W" and not weekdays:
                fits = (day - begin).days % 7 == 0
            elif repeat == "P2W":
                fits = fits and ((day - begin).days // 7) % 2 == 0
            elif repeat == "P1M":
                fits = day.day == begin.day
            elif repeat == "P1Y":
                fits = (day.month, day.day) == (begin.month, begin.day)
            if fits and day.isoformat() not in except_days:
                yield stamp(day, schedule.get("startTime"))
            day += step

    for item in graph:
        if "Event" not in str(item["@type"]):
            continue
        place = by_id.get((item.get("location") or [{}])[0].get("@id"), {})
        geo, address = place.get("geo") or {}, place.get("address") or {}
        lat, lon, approx = located(towns, geo, address.get("postalCode"), address.get("addressLocality"))
        tags = [t for t in names(item, "BayernCloud - Klassifizierung") if not t.startswith("sonstige ") and t != "Veranstaltungen & Erlebnisse"]
        # "mein.toubiz" also has a mark for families, but it is set for almost anything, art exhibitions included.
        hints = [*names(item, "destination.one - Features"), *names(item, "Feratel - Merkmale - Events")]
        family = True if re.search(r"Familie|Kinder", " ".join([*tags, *hints])) else None
        schedules = item.get("eventSchedule") or []
        single = schedules[0] if len(schedules) == 1 else {}
        span = None
        if single and not single.get("repeatFrequency") and (single.get("endDate") or "")[:10] > (single.get("startDate") or "")[:10]:
            span = tuple(dt.date.fromisoformat(single[k][:10]) for k in ("startDate", "endDate"))
        licence = next(names(item, "Lizenzen"), "")
        if "NC" in licence or "ND" in licence:
            continue
        yield event(
            "by", item.get("name"), lat=lat, lon=lon, approx=approx, tags=tags,
            dates=[d for s in schedules for d in days(s)], span=span, venue=place.get("name"), city=address.get("addressLocality"),
            url=item.get("sameAs") if isinstance(item.get("sameAs"), str) else item.get("url"), text=item.get("description"), family=family,
            free=True if "Eintritt frei" in hints or "kostenfrei" in hints else None,
            credit=licence if licence and licence != "CC BY-SA 4.0" else None,
        )


def berlin(towns):
    base = "https://api-v2.kulturdaten.berlin/api"

    def pages(kind, count=None):
        first = fetch_json(f"{base}/{kind}?page=1&pageSize=500")["data"]
        total = -(-first["totalCount"] // 500)
        with ThreadPoolExecutor(6) as pool:
            rest = pool.map(lambda n: fetch_json(f"{base}/{kind}?page={n}&pageSize=500")["data"][kind], range(2, total + 1))
            return first[kind] + [x for page in rest for x in page]

    tags = {t["identifier"]: t["title"].get("de", "") for t in fetch_json(f"{base}/tags")["data"]["tags"]}
    with ThreadPoolExecutor(3) as pool:
        events, attractions, locations = pool.map(pages, ("events", "attractions", "locations"))
    attractions = {x["identifier"]: x for x in attractions}
    locations = {x["identifier"]: x for x in locations}
    for item in events:
        if item.get("status") != "event.published" or item.get("scheduleStatus") != "event.scheduled" or not item.get("locations"):
            continue
        what = attractions.get(item["attractions"][0]["referenceId"], {})
        where = locations.get(item["locations"][0]["referenceId"], {})
        address, when = where.get("address") or {}, item["schedule"]
        found = towns.find(address.get("postalCode"))
        if where.get("isVirtual") or not found or {"attraction.category.Police", "attraction.category.Politics"} & set(what.get("tags", [])):
            continue
        own = [tags.get(t, "") for t in what.get("tags", [])]
        text = plain((what.get("description") or {}).get("de"))
        begin, end = when["startDate"], when.get("endDate") or when["startDate"]
        long = end > begin
        # The platform opens its data "for reuse by everyone" but names no licence. So only facts are taken over:
        # the description helps to recognise what is for families and free of charge, but is not passed on.
        found_event = event(
            "be", (what.get("title") or item["attractions"][0]["referenceLabel"]).get("de"), lat=found[0], lon=found[1], approx=True, tags=own,
            dates=[stamp(begin, when.get("startTime"))], span=(dt.date.fromisoformat(begin), dt.date.fromisoformat(end)) if long else None,
            venue=(where.get("title") or {}).get("de"), city="Berlin", url=what.get("website"), text=text,
            family=True if "Kinder" in " ".join(own) else None, free=(item.get("admission") or {}).get("ticketType") == "ticketType.freeOfCharge" or None,
        )
        if found_event:
            found_event.pop("b", None)
        yield found_event


def schleswig_holstein(towns):
    # The file gets a new address now and then, so ask the catalogue first.
    catalogue = fetch_json("https://opendata.schleswig-holstein.de/api/3/action/package_show?id=a7a32f11-6249-463b-aa28-bb6b229c2d8a")
    data = fetch(next(r["url"] for r in catalogue["result"]["resources"] if ".json" in r["url"]))
    items = json.loads(gzip.decompress(data) if data[:2] == b"\x1f\x8b" else data)

    def german(value):
        return (value or {}).get("de") or ""

    for item in items:
        if item.get("cancelled") or item.get("noInternetPublication"):
            continue
        # Events entered at a known venue have their place there, with 0/0 in the event itself.
        place = item.get("location") or {}
        geo = next((g for g in (item.get("geoInfo"), place.get("geoInfo")) if g and (g.get("coordinates") or {}).get("latitude")), place.get("geoInfo") or {})
        lat, lon, approx = located(towns, geo.get("coordinates") or {}, geo.get("zipcode"), geo.get("city"))
        tags = [german(c.get("i18nName")) for c in item.get("categories") or []]
        if any(t.strip() in ("Gottesdienste", "Religion / Gottesdienste") for t in tags):
            continue
        tags = [t for t in tags if not t.startswith(("sonstige", "Sonstige", "Touristische", "individuelle", "Highlight"))]
        gone = {(d.get("date"), d.get("startTime")) for d in item.get("cancelledEventDates") or [] if isinstance(d, dict)}
        licence = german((item.get("mediaLicense") or {}).get("i18nName")).replace("-", " ", 1)
        author = plain(item.get("author"), 60)
        groups = " ".join(german(g.get("i18nName")) for g in item.get("targetGroups") or [])
        yield event(
            "sh", german(item.get("title")), lat=lat, lon=lon, approx=approx, tags=tags,
            dates=[stamp(d["date"], d.get("startTime")) for d in item.get("eventDates") or [] if (d.get("date"), d.get("startTime")) not in gone],
            venue=german(place.get("title")), city=re.sub(r"\s+OT .*", "", geo.get("city") or ""), url=german(item.get("link")) or german(item.get("bookingLink")),
            text=german(item.get("shortDescription")) or german(item.get("longDescription")),
            family=True if any("Kinder" in t or "Famili" in t for t in [*tags, groups]) else None, free=(item.get("pricing") or {}).get("freeOfCharge") or None,
            credit=" · ".join(x for x in (licence, author) if x),
        )


def rhineland_palatinate(towns):
    for item in fetch_json("https://open-rlp.egovernor.de/metaData/event/data"):
        place = item.get("location") or {}
        found = towns.find(place.get("postalCode"), place.get("addressLocality"))
        if not found or not item.get("startDate"):
            continue
        begin, end = item["startDate"], item.get("endDate") or item["startDate"]
        days = (dt.date.fromisoformat(begin[:10]), dt.date.fromisoformat(end[:10]))
        long = (days[1] - days[0]).days > 0
        yield event(
            "rp", item["name"], lat=found[0], lon=found[1], approx=True, dates=[stamp(begin[:10], begin[11:16])], span=days if long else None,
            venue=place.get("name") or place.get("streetAddress"), city=place.get("addressLocality"), text=item.get("description"),
        )


def cologne(towns):
    for item in fetch_json(f"https://www.stadt-koeln.de/externe-dienste/open-data/events-od.php?ndays={DAYS}")["items"]:
        begin, end = item["beginndatum"], item["endedatum"] or item["beginndatum"]
        span = (dt.date.fromisoformat(begin), dt.date.fromisoformat(end)) if end > begin else None
        found = None if item.get("latitude") else towns.find(item.get("plz"), "Köln")
        lat, lon = (float(item["latitude"]), float(item["longitude"])) if item.get("latitude") else (found or (None, None))[:2]
        yield event(
            "k", item["title"], lat=lat, lon=lon, approx=bool(found), dates=[stamp(begin, clock(item.get("uhrzeit")))], span=span,
            venue=item.get("veranstaltungsort"), city="Köln", url=item.get("link"), text=item.get("description"),
            free=True if FREE.search(item.get("preis") or "") else None,
        )


def neuss(towns):
    day = today()
    where = urllib.parse.quote(f"datetimeend >= date'{day}' and datetimestart <= date'{day + dt.timedelta(days=DAYS)}'")
    center = towns.find("41460")
    for item in fetch_json(f"https://opendata.rhein-kreis-neuss.de/api/v2/catalog/datasets/stadt-neuss-veranstaltungskalender/exports/json?where={where}"):
        begin = local_time(item["datetimestart"])
        end = local_time(item["datetimeend"] or item["datetimestart"])
        at = re.search(r"!3d(-?[\d.]+)!4d(-?[\d.]+)", item.get("placeurl") or "")
        lat, lon = (float(at[1]), float(at[2])) if at else center[:2]
        yield event(
            "ne", item["name"], lat=lat, lon=lon, approx=not at, dates=[stamp(begin.date(), begin.strftime("%H:%M"))],
            span=(begin.date(), end.date()) if (end - begin).days > 1 else None, tags=[item.get("kategorie") or ""],
            venue=item.get("ort"), city="Neuss", url=item.get("url"), text=item.get("info"),
        )


def ingolstadt(towns):
    venues = {v["id"]: v for v in fetch_json("https://ingolstadt.live/api/v1/venues/?type=json")["data"]}
    for item in fetch_json("https://ingolstadt.live/api/v1/getAllEvents/?type=json")["data"]:
        venue = venues.get(item.get("venueId"), {})
        found = towns.find(venue.get("postalCode"), "Ingolstadt") or towns.find("85049")
        if item.get("isCancelled") or not item.get("startDate"):
            continue
        end = (item.get("endDate") or item["startDate"])[:10]
        span, day = None, item["startDate"][:10]
        if item.get("isPermanent"):
            span = (dt.date.fromisoformat(day), today() + dt.timedelta(days=DAYS))
        elif item.get("isRepeating"):
            day = (item.get("nextDate") or day)[:10]
        elif end > day:
            span = (dt.date.fromisoformat(day), dt.date.fromisoformat(end))
        yield event(
            "in", item["name"], lat=found[0], lon=found[1], approx=True, dates=[stamp(day, item.get("startTime"))], span=span,
            tags=item.get("categories") or [], venue=venue.get("name"), city=venue.get("city") or "Ingolstadt", url=item.get("eventURL"),
            text=item.get("description") or item.get("subtitle"), family=True if {"Kinder", "Familien"} & set(item.get("targetGroups") or []) else None,
        )


def karlsruhe(towns):
    center = towns.find("76133")
    for item in ET.fromstring(fetch("https://kalender.karlsruhe.de/db/termine/rss")).iter("item"):
        get = lambda key: item.findtext(key) or ""
        when = dt.datetime.strptime(get("pubDate"), "%a, %d %b %Y %H:%M:%S %z")
        parts = [p.strip() for p in plain(get("description")).split(" - ")]
        has_venue = len(parts) > 2 and len(parts[1]) < 70
        area = re.search(r"/termine/([\w-]+)/", get("link"))
        yield event(
            "ka", get("title"), lat=center[0], lon=center[1], approx=True, tags=[area[1]] if area else [],
            dates=[stamp(when.date(), when.strftime("%H:%M"))], venue=parts[1] if has_venue else "", city="Karlsruhe", url=get("link"),
            text=" - ".join(parts[2 if has_venue else 1:]),
        )


# League at OpenLigaDB -> name and sport as shown
LEAGUES = {
    "bl1": "Bundesliga", "bl2": "2. Bundesliga", "bl3": "3. Liga", "dfb": "DFB-Pokal", "ffb1": "Frauen-Bundesliga", "dfbf": "DFB-Pokal der Frauen",
    "del": "Deutsche Eishockey Liga", "DEL2": "DEL2, Eishockey", "rln": "Regionalliga Nord", "rlno": "Regionalliga Nordost",
}


def season(day):
    return day.year if day.month >= 7 else day.year - 1


def leagues(towns):
    venues = json.loads((ROOT / "data" / "venues.json").read_text(encoding="utf-8"))["venues"]
    with ThreadPoolExecutor(5) as pool:
        plans = pool.map(lambda key: fetch_json(f"https://api.openligadb.de/getmatchdata/{key}/{season(today())}"), LEAGUES)
    for name, matches in zip(LEAGUES.values(), plans):
        for match in matches:
            home, guest = match["team1"]["teamName"], match["team2"]["teamName"]
            if home not in venues or not match.get("matchDateTimeUTC"):
                continue
            venue, lat, lon = venues[home]
            when = local_time(match["matchDateTimeUTC"])
            yield event(
                "li", f"{home} – {guest}", lat=lat, lon=lon, kind="sport", dates=[stamp(when.date(), when.strftime("%H:%M"))],
                venue=venue, city=towns.nearest(lat, lon), text=f"{name}, {match['group']['groupName']}. Heimspiel von {home}.", family=False, free=False,
            )


READERS = {
    "by": bavaria, "be": berlin, "sh": schleswig_holstein, "rp": rhineland_palatinate, "k": cologne, "ne": neuss, "in": ingolstadt,
    "ka": karlsruhe, "li": leagues,
}


def read(source, towns):
    """All events of a source, with the dates of equal ones put together."""
    found = {}
    for item in READERS[source](towns):
        if not item:
            continue
        same = found.setdefault((item["n"].lower(), item.get("l"), item.get("c"), "r" in item), item)
        if same is not item:
            if "d" in item:
                same["d"] = sorted({*same["d"], *item["d"]})[:MAX_DATES]
            else:
                same["r"] = [min(same["r"][0], item["r"][0]), max(same["r"][1], item["r"][1])]
    return list(found.values())


def without_doubles(events):
    """Leaves out events that a second source has too: same name, same day, close together."""
    seen, result = {}, []
    for item in events:
        key = (re.sub(r"\W", "", item["n"].lower())[:40], (item.get("d") or item["r"])[0][:10])
        if any(distance_km((o["y"], o["x"]), (item["y"], item["x"])) < 8 and o["s"] != item["s"] for o in seen.get(key, [])):
            continue
        seen.setdefault(key, []).append(item)
        result.append(item)
    return result
