# Technical notes

## How it fits together

| Path | What |
| --- | --- |
| `scripts/update.py` | runs all sources side by side, writes `public/data` |
| `scripts/events.py` | one reader per event source, categories, family filter |
| `scripts/places.py` | places and camp sites from OpenStreetMap |
| `scripts/streaming.py` | films and series from TMDB; services and hand-picked lists are in `data/streaming.json` |
| `scripts/venues_index.py` | by hand each summer: home grounds of the league teams, `data/venues.json` |
| `scripts/europe_index.py` | by hand about once a year: towns, islands, lakes and regions of Europe with German names, `app/assets/europe.json` |
| `scripts/places_index.py` | by hand about once a year: German towns for the search, `app/assets/places.json`, and positions of postal codes, `data/postcodes.json`. GeoNames mixes places with companies that have their own code; the postal code areas of OpenStreetMap tell them apart, and the script stops if one of these codes has no town |
| `scripts/preview.py` | serves the browser preview with local data |
| `app/` | the Flutter app |
| `.github/workflows/update.yml` | builds the website and collects its data, every morning and after every push to `main` |

The website is the same app, built for the browser, with the data next to it. So it is always up to date with `main`; nothing has to be done for it.

Collected data is never committed, it would make the repository grow by megabytes a day. The workflow builds it and hands it straight to GitHub Pages.

## Data files

`public/data/events/48_11.json` holds everything between 48 and 49 degrees north and 11 and 12 degrees east; `places/` works the same way. `camping/44_10.json` covers two degrees each way, as people search in a wider radius there. `camping_names.json` (about 1.2 MB compressed) has the names of all camp sites in Europe and is only loaded when somebody searches by name; the details then come from the tile. `index.json` lists the tiles that exist and the sources with their date.

The short field names are explained at the top of `scripts/events.py` and `scripts/places.py`. Events cover the next 60 days. Kinds must be the same in the scripts and in `app/lib/kinds.dart`; a test checks that. The app ignores kinds of places it does not know, so new ones can be added without breaking installed versions.

## Streaming

`streaming.json` has the most popular titles per service and the lists across all of them. TMDB needs a token: a "Read Access Token" for non-commercial use from [TMDB](https://www.themoviedb.org/settings/api), stored as the repository secret `TMDB_TOKEN`. Without it the run leaves streaming out and reports an error. The logo of TMDB and its sentence have to stay on the page, and JustWatch has to be named.

In `data/streaming.json`:

- `services`: `match` holds the names TMDB uses. Upper and lower case, spaces and `+` or "Plus" do not matter.
- `"kind": "top"`: the best rated among the `pool` pages of the most popular titles, with at least `minVotes` votes.
- Hand-picked lists: `titles` as "Title (year)", best with the original title. Long German titles sometimes fail in TMDB's search, shorter ones work. Only what runs right now is shown. `strictYear` refuses hits that are more than a year off, `maxFsk` leaves out titles with a higher German age rating, `fskExceptions` are shown all the same, because TMDB lists many preschool series too high.
- The app has icons for the lists `top`, `cosy` and `kinder`.

## When a source fails

Each source is stored on its own in `build/` (kept between runs in the Actions cache). A single streaming service or list that fails keeps its part of the last state. If one fails, or returns far fewer entries than usual (`SMALLEST` in `update.py`), its last good state is used for up to 14 days, and the run is reported as failed. If the tests fail, nothing is published and the site keeps the old data.

OpenStreetMap is only asked once a week. Camp sites are requested for several countries at a time (`CAMPING_TOGETHER`), because many small requests get slowed down; each answer says how many entries to expect, and an incomplete one is refused. Each country keeps its own last good state. The public Overpass server is meant for light use, which is also why the app never asks it directly.

kulturdaten.berlin opens its data "for reuse by everyone" but names no licence. The app therefore only shows facts from there (title, time, place, link), not the descriptions.

## Adding an event source

1. Check that the licence allows reuse and that no key is needed (or put the key into a repository secret).
2. Add a reader to `events.py` that yields `event(...)`, plus entries in `SOURCES`, `READERS` and in `SMALLEST` in `update.py`.
3. `python scripts/update.py --raw some/folder` keeps the answers, so repeated runs do not ask the sources again.
4. Update the note in `CoverageNote` (`app/lib/events_page.dart`) and the README.

**All 16 states at once:** the [knowledge graph of the German National Tourist Board](https://open-data-germany.org/en/retrieve-open-data/) has events from every state. It needs a key that is requested by mail. Not built in yet.

Looked at and left out: Moers, Wesel, Hamm and Ruhr Tourismus (not under an open licence), Krefeld and Geldern (addresses in the catalogue no longer work), Ticketmaster (needs a key, and its terms only allow storing data for a short time).

## What gets sorted out

Consultation hours, council meetings, blood donation and church services are left out (`NOT_LEISURE`). "Family" comes from the source's own labels or from words in the title; in descriptions only clear phrases count. All of this is guesswork by keywords and will be wrong at times.

## App

- Browser: Flutter would fetch its drawing engine and fonts from Google. `--no-web-resources-cdn`, the bundled Roboto and `web/flutter_bootstrap.js` prevent that, and the Content Security Policy in `web/index.html` blocks everything but the four services the app needs. A new service has to be added there. Roboto has no emojis, so the scripts take them out of the data, and the app uses icons instead.
- Preview: `flutter build web --no-web-resources-cdn --dart-define=DATA_URL=http://localhost:5219/data`, then `python scripts/preview.py 5219 app/build/web`
- Release key: outside the repository, in `keys/activityfinder` in the home folder. Without it, a release build is signed with the debug key.
- The version is in `pubspec.yaml` and `settings_page.dart`; a test compares them.
- Permissions: internet and the rough position, the latter only after a tap.

## Making a release

Flutter writes the folder it builds in into the app. So a release is built from a fresh copy in a neutral folder:

1. Raise the version in `pubspec.yaml`, `settings_page.dart` and the download link in the README, then run the tests and commit.
2. `git clone <this folder> C:/src/ActivityFinder`, there in `app`: `flutter build apk --release`
3. `python scripts/check_release.py <app-release.apk>` must find no folders. It also prints the checksum for the release notes.
4. Name the file `ActivityFinder-<version>.apk`, upload it as a draft release, push, then publish the draft. So the tag points to the right commit. The website publishes itself with the push.
