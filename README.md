# ActivityFinder 🌅

**What is on near me today?** A website and Android app with events, family trips, ideas for the day, streaming charts for Germany, and a camp site search for all of Europe. In **German and English**, in the style of [Durchblick](https://github.com/KungFuBrot/Durchblick) and [OpenHikeAndBike](https://github.com/KungFuBrot/OpenHikeAndBike).

### ➜ [Open in the browser](https://kungfubrot.github.io/ActivityFinder/) or [install the Android app](#install)

<img src="docs/discover.jpg" alt="Events near Regensburg, by day and with their distance" width="200"> <img src="docs/family.jpg" alt="Events for children in Berlin" width="200"> <img src="docs/ideas.jpg" alt="Today's weather and ideas that suit it" width="200"> <img src="docs/camping.jpg" alt="Camp sites around Lake Garda" width="200">

## Install

1. On the phone, download [ActivityFinder-1.2.0.apk](https://github.com/KungFuBrot/ActivityFinder/releases/download/v1.2.0/ActivityFinder-1.2.0.apk) (Android 8 or newer).
2. Open the file. Android asks once whether your browser may install apps: allow it.
3. If Play Protect warns about an unknown developer, choose **More details → Install anyway**. The app is not in the Play Store, so Google does not know it.

**Update:** install the newer file from the [releases](https://github.com/KungFuBrot/ActivityFinder/releases) over the old one. New events arrive by themselves every morning.

## What it shows

- **Discover:** events by period and kind, sport included, and 29,000 places to go, from climbing halls to castles
- **Family:** events for children, trips (also for rainy days) and films for the sofa
- **Ideas:** suggestions that suit today's weather, each with the nearest place for it
- **Streaming:** popular films and series per service in Germany, new every morning, with cosy mysteries and titles for children from about 4
- **Camping:** 53,000 camp sites and motorhome pitches in 46 European countries, around any town, island, lake or region, or by name

Lists can be shown on a map. On the phone, what was loaded once also works offline.

## Good to know

- **Events depend on open data.** Good coverage: Bavaria, Berlin, Schleswig-Holstein and Karlsruhe; some for Cologne, Neuss, Ingolstadt and Rhineland-Palatinate. Elsewhere the app only knows league matches and says so. Places to go cover all of Germany.
- **Camping leaves out** Russia, Belarus and Ukraine because of the war, and Turkey.
- **Your place stays on your device.** The app downloads files for rough areas and rounds the position for the weather. No account, no cookies, no tracking, no ads, and the website loads nothing from Google.

## Run it yourself

```sh
python scripts/update.py             # collect the data, no packages needed
python -m unittest discover tests
cd app && flutter test && flutter build apk
```

What it is meant to be: [docs/SPEC.md](docs/SPEC.md). Data sources, file format and yearly maintenance: [docs/technical.md](docs/technical.md)

## Sources

[BayernCloud Tourismus](https://bayerncloud.digital/), [kulturdaten.berlin](https://kulturdaten.berlin/), [Open Data Schleswig-Holstein](https://opendata.schleswig-holstein.de/), [Rhineland-Palatinate](https://www.rlpdirekt.de/), [Cologne](https://www.offenedaten-koeln.de/), [Neuss](https://opendata.rhein-kreis-neuss.de/), [Ingolstadt](https://ingolstadt.live/), [Karlsruhe](https://kalender.karlsruhe.de/), [OpenLigaDB](https://www.openligadb.de/), [OpenStreetMap contributors](https://www.openstreetmap.org/copyright) (ODbL), [Bright Sky](https://brightsky.dev/) (German weather service), [GeoNames](https://www.geonames.org/) (CC BY 4.0), [TMDB](https://www.themoviedb.org/) and JustWatch. Licences are shown in the app.

This product uses the TMDB API but is not endorsed or certified by TMDB.
