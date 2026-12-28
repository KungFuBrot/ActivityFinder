# ActivityFinder: specification

What it is supposed to be. How it is built is in [technical.md](technical.md). Planned changes are GitHub issues, not part of this file.

## Purpose

What is on near me today? For evenings, weekends, families and holidays. Website and Android app, German and English.

## Areas

| Area | Content |
| --- | --- |
| Discover | Events by period and kind, sport included, and places to go |
| Family | Events for children, trips (also for rainy days), films for the sofa |
| Ideas | Suggestions that suit today's weather, each with the nearest place for it |
| Streaming | The most popular films and series of each service in Germany, the best rated of them, cosy mysteries, and titles for children from about 4 |
| Camping | Camp sites and motorhome pitches in 46 European countries, by place, region or name |

Lists can be shown on a map. What was loaded once also works offline on the phone.

## Rules

- Events depend on open data. Where there is none, the app says so instead of looking empty.
- The place stays on the device. The app downloads files for rough areas and rounds the position for the weather.
- No account, no cookies, no tracking, no ads.
- New data arrives every morning. If a source fails, its last good state is used for up to 14 days.
- No consultation hours, council meetings, blood donation or church services.

## Decisions that stand

- The app is always published as a website too.
- Camping leaves out Russia, Belarus, Ukraine and Turkey.
- Of kulturdaten.berlin only facts are shown, not the descriptions, because it names no licence.
- Ticketmaster is not used, its terms do not allow keeping the data.

- Streaming stood on a site of its own until December 2026. Its lists and the daily update moved here.
- Cosy mysteries and titles for children are hand-picked lists. Films for children have no age rating above 0. Some preschool series are shown although TMDB rates them higher.
- No date on which a title leaves a service: no open source has it.

## Known gap

Events are good in Bavaria, Berlin, Schleswig-Holstein and Karlsruhe, and thin elsewhere. The knowledge graph of the German National Tourist Board would cover all states, but needs a key.
