"""Small helpers shared by the data scripts. Only the Python standard library."""

import datetime as dt
import hashlib
import html
import json
import math
import re
import time
import unicodedata
import urllib.error
import urllib.parse
import urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "public" / "data"
PLACES = ROOT / "app" / "assets" / "places.json"
POSTCODES = ROOT / "data" / "postcodes.json"
EUROPE = ROOT / "app" / "assets" / "europe.json"

# Camp sites are collected in these countries. Left out: Russia, Belarus and Ukraine because of the war, and Turkey.
COUNTRIES = (
    "DE FR IT ES PT AD AT CH LI GB IE NL BE LU DK SE NO FI IS EE LV LT PL CZ SK HU SI HR BA RS ME MK AL XK BG RO MD GR CY MT SM MC FO IM JE GG GI"
).split()

# A plain name without contact details, on purpose.
USER_AGENT = "ActivityFinder/1.0"

# Set by update.py --raw: keeps every answer, so that working on the scripts does not ask the sources again.
raw_folder = None


def fetch(url, form=None, timeout=100, tries=3, accept="*/*", headers=None):
    """Body of an answer. Tries again after server errors, not after a plain "no"."""
    kept = None
    if raw_folder:
        kept = Path(raw_folder) / hashlib.sha256((url + json.dumps(form, sort_keys=True)).encode()).hexdigest()[:24]
        if kept.exists():
            return kept.read_bytes()
    body = urllib.parse.urlencode(form).encode() if form else None
    for attempt in range(tries):
        try:
            request = urllib.request.Request(url, body, {"User-Agent": USER_AGENT, "Accept": accept, **(headers or {})})
            with urllib.request.urlopen(request, timeout=timeout) as answer:
                data = answer.read()
            if kept:
                kept.parent.mkdir(parents=True, exist_ok=True)
                kept.write_bytes(data)
            return data
        except urllib.error.HTTPError as error:
            if error.code < 500 and error.code != 429 or attempt == tries - 1:
                raise
        except (urllib.error.URLError, TimeoutError, ConnectionError):
            if attempt == tries - 1:
                raise
        time.sleep(5 * 3**attempt)


def fetch_json(url, **options):
    return json.loads(fetch(url, **options))


# ---------------------------------------------------------------- texts


def plain(text, limit=None):
    """Text without HTML and mail addresses, shortened at a word."""
    if not text:
        return ""
    text = re.sub(r"(?i)<br\s*/?>|</p>|</li>|</div>", " ", str(text))
    text = html.unescape(re.sub(r"<[^>]+>", "", text))
    text = re.sub(r"\S+@\S+\.\w+", "", text)
    # Emojis and the invisible marks between them: the font of the app has none.
    text = "".join(c for c in unicodedata.normalize("NFC", text) if ord(c) < 0x2190 and c != "\u200d" or unicodedata.category(c) not in ("So", "Sk", "Cf", "Mn"))
    text = re.sub(r"[\s\u00a0\u00ad\u200b]+", " ", text).strip()
    if limit and len(text) > limit:
        text = text[:limit].rsplit(" ", 1)[0].rstrip(" ,;:-–(") + " …"
    return text


def link(url):
    """A usable https address or None. The app opens nothing else."""
    url = (url or "").strip()
    if not url or " " in url or "@" in url:
        return None
    if url.startswith("http://"):
        url = "https://" + url[7:]
    elif not url.startswith("https://"):
        if "://" in url or not re.match(r"^[\w-]+(\.[\w-]+)+(/|$)", url):
            return None
        url = "https://" + url
    try:
        host = urllib.parse.urlsplit(url).hostname or ""
    except ValueError:
        return None
    return url if "." in host and len(url) <= 400 else None


# ---------------------------------------------------------------- time


def berlin_offset(moment):
    """Hours between UTC and German time at a UTC moment. (Windows has no time zone data for Python.)"""

    def last_sunday(month):
        day = dt.datetime(moment.year, month, 31)
        return day - dt.timedelta(days=(day.weekday() + 1) % 7) + dt.timedelta(hours=1)

    return 2 if last_sunday(3) <= moment.replace(tzinfo=None) < last_sunday(10) else 1


def local_time(text):
    """ISO time with any offset -> German local time without offset."""
    moment = dt.datetime.fromisoformat(text.replace("Z", "+00:00"))
    if moment.tzinfo is None:
        return moment
    utc = moment.astimezone(dt.timezone.utc).replace(tzinfo=None)
    return utc + dt.timedelta(hours=berlin_offset(utc))


def today():
    now = dt.datetime.now(dt.timezone.utc).replace(tzinfo=None)
    return (now + dt.timedelta(hours=berlin_offset(now))).date()


# ---------------------------------------------------------------- places


def in_germany(lat, lon):
    return 47.2 <= lat <= 55.1 and 5.8 <= lon <= 15.1


def in_europe(lat, lon):
    """With the Canary Islands and the Azores, without the overseas parts of France and the Netherlands."""
    return 27 <= lat <= 72 and -32 <= lon <= 35


def distance_km(a, b):
    lat = math.radians((a[0] + b[0]) / 2)
    return 111.2 * math.hypot(a[0] - b[0], (a[1] - b[1]) * math.cos(lat))


class Towns:
    """Postal codes and towns. The towns are the list that also serves the place search in the app."""

    def __init__(self):
        rows = json.loads(PLACES.read_text(encoding="utf-8"))["places"]
        # Every code has its own position: in Berlin they are up to 40 kilometres apart.
        self.by_code = json.loads(POSTCODES.read_text(encoding="utf-8"))["codes"]
        self.by_name, self.grid = {}, {}
        for name, _, _, lat, lon in rows:
            self.by_name.setdefault(name.lower(), []).append((lat, lon, name))
            self.grid.setdefault((int(lat * 5), int(lon * 5)), []).append((lat, lon, name))

    def find(self, code, city=None):
        """Middle of a postal code; without a code only if the town's name is unique."""
        if code and str(code).strip() in self.by_code:
            return self.by_code[str(code).strip()]
        same = self.by_name.get((city or "").strip().lower(), [])
        return same[0] if len(same) == 1 else None

    def nearest(self, lat, lon):
        return nearest(self.grid, lat, lon)


class EuropeanTowns:
    """Towns from 1,000 people in Europe, to say near which one a camp site is."""

    def __init__(self):
        self.grid = {}
        for name, _, _, lat, lon, kind in json.loads(EUROPE.read_text(encoding="utf-8"))["places"]:
            if kind == "t":
                self.grid.setdefault((int(lat * 5), int(lon * 5)), []).append((lat, lon, name))

    def nearest(self, lat, lon):
        return nearest(self.grid, lat, lon, reach=3)


def nearest(grid, lat, lon, reach=1):
    y, x, steps = int(lat * 5), int(lon * 5), range(-reach, reach + 1)
    near = [t for dy in steps for dx in steps for t in grid.get((y + dy, x + dx), [])]
    return min(near, key=lambda t: distance_km(t, (lat, lon)))[2] if near else ""


# ---------------------------------------------------------------- files


def write(path, value):
    path.parent.mkdir(parents=True, exist_ok=True)
    text = json.dumps(value, ensure_ascii=False, separators=(",", ":"))
    path.write_text(text + "\n", encoding="utf-8", newline="\n")
    return len(text)


def write_tiles(folder, items, stamp, size=1):
    """One file per [size] degrees of latitude and longitude, named after its south-west corner. Returns the names."""
    tiles = {}
    for item in items:
        tiles.setdefault(f"{math.floor(item['y'] / size) * size}_{math.floor(item['x'] / size) * size}", []).append(item)
    folder.mkdir(parents=True, exist_ok=True)
    for old in folder.glob("*.json"):
        if old.stem not in tiles:
            old.unlink()
    for name, content in tiles.items():
        write(folder / f"{name}.json", {"schema_version": 1, "generated_at": stamp, "items": content})
    return sorted(tiles)
