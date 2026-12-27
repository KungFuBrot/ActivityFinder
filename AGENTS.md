# Working on ActivityFinder

Flutter app in `app/`, the website is the same app built for the browser. Python scripts (`scripts/`, standard library only) collect the data, which is never committed.

## Read first, only what you need

- [docs/SPEC.md](docs/SPEC.md): what it is for, and decisions that stand
- [docs/technical.md](docs/technical.md): scripts, data files, failing sources, adding a source, yearly maintenance, releases

## Commands

| Command | Purpose |
| --- | --- |
| `python scripts/update.py` | Collect the data into `public/data` |
| `python scripts/update.py --raw some/folder` | Keep the answers, so that sources are not asked again |
| `python -m unittest discover tests` | Data |
| `cd app && flutter test` | App |
| `python scripts/preview.py 5219 app/build/web` | Browser preview with local data, see `docs/technical.md` for the build before it |

## Rules

- A new source needs a licence that allows reuse. Without one, show facts at most.
- Be gentle with public servers: OpenStreetMap is asked once a week, the app never asks it directly.
- Kinds of events and places are the same in the scripts and in `app/lib/kinds.dart`, a test checks that.
- The website loads nothing from Google. A new outside service has to be added to the Content Security Policy in `app/web/index.html`.
- Never commit collected data.
- App texts exist in German and English.
- The version stands in `pubspec.yaml` and `settings_page.dart`, a test compares them.
- A push to `main` publishes the website with fresh data, the app needs a release by hand. Push and release only after the owner has said yes.
- Signing keys stay outside the repository. Never print or commit them. Without the same key no installed app can be updated.
- No private data in tracked files or packages: no folder paths of a computer, names, addresses or mail. Commit with a GitHub noreply address. Flutter and other build tools write the build folder into the app, so releases are built in a neutral folder and checked with `scripts/check_release.py`.
- Docs are English and short. When behaviour changes, update `docs/SPEC.md` in the same change.
