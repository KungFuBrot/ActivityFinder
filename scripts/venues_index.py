"""Builds data/venues.json: where the teams of the leagues in events.py play at home.

Run by hand when a new season starts. Source: Wikidata (CC0), additions below.
"""

import datetime as dt
import json

from common import ROOT, fetch, fetch_json, write
from events import LEAGUES, season

# Wikidata does not know the ground of these teams or names the wrong one. The positions still come from there.
GROUNDS = {
    "RB Leipzig": "Red Bull Arena", "Red Bull München": "SAP Garden", "Bietigheim Steelers": "EgeTrans Arena", "Grizzlys Wolfsburg": "Eis Arena Wolfsburg",
    "Krefeld Pinguine": "Yayla-Arena", "Löwen Frankfurt": "Eissporthalle Frankfurt", "Pinguins Bremerhaven": "Eisarena Bremerhaven",
    "Schwenninger Wild Wings": "Helios Arena", "Straubing Tigers": "Eisstadion am Pulverturm", "Dresdner Eislöwen": "Joynext Arena",
    "EC Bad Nauheim": "Colonel-Knight-Stadion", "EV Landshut": "Eisstadion am Gutenbergweg", "Eisbären Regensburg": "Donau-Arena",
    "Eispiraten Crimmitschau": "Eisstadion im Sahnpark", "Ravensburg Towerstars": "CHG Arena", "Starbulls Rosenheim": "Rofa-Stadion",
    "Blue Devils Weiden": "Hans-Schröpf-Arena", "ECDC Memmingen": "Eissporthalle Memmingen", "Erzgebirge Aue": "Erzgebirgsstadion",
    "Viktoria Köln": "Sportpark Höhenberg", "1. FC Lok Leipzig": "Bruno-Plache-Stadion", "SC Freiburg Frauen": "Dreisamstadion",
    "Eintracht Frankfurt Frauen": "Stadion am Brentanobad", "VfL Wolfsburg Frauen": "AOK Stadion", "Bayer 04 Leverkusen Frauen": "Ulrich-Haberland-Stadion",
    "TSG 1899 Hoffenheim Frauen": "Dietmar-Hopp-Stadion", "SV Werder Bremen Frauen": "Weserstadion Platz 11", "SC Weiche Flensburg 08": "Manfred-Werner-Stadion",
    "SpVgg Drochtersen/Assel": "Kehdinger Stadion", "HSC Hannover": "Stadion an der Constantinstraße", "VSG Altglienicke Berlin": "Friedrich-Ludwig-Jahn-Sportpark",
    "FSV 63 Luckenwalde": "Werner-Seelenbinder-Stadion",
}


def wikidata(query):
    answer = fetch("https://query.wikidata.org/sparql", form={"query": query}, accept="application/sparql-results+json")
    return [{k: v["value"] for k, v in row.items()} for row in json.loads(answer)["results"]["bindings"]]


def main():
    teams = {}
    year = season(dt.date.today())
    for league in LEAGUES:
        for match in fetch_json(f"https://api.openligadb.de/getmatchdata/{league}/{year}"):
            for team in (match["team1"], match["team2"]):
                teams[team["teamName"]] = teams.get(team["teamName"]) or team.get("wikidataId")
    ids = " ".join(f"wd:{q}" for q in teams.values() if q)
    names = " ".join(json.dumps(n, ensure_ascii=False) + "@de" for n, q in teams.items() if not q)
    label = 'SERVICE wikibase:label { bd:serviceParam wikibase:language "de,en". }'
    rows = wikidata(
        f"SELECT ?team ?venue ?venueLabel ?at WHERE {{ VALUES ?team {{ {ids} }} ?team wdt:P115 ?venue. ?venue wdt:P625 ?at. {label} }}"
    )
    by_id = {r["team"].rsplit("/", 1)[1]: r for r in rows}
    rows = wikidata(
        f"SELECT ?name ?venue ?venueLabel ?at WHERE {{ VALUES ?name {{ {names} }} ?team rdfs:label|skos:altLabel ?name; "
        f"wdt:P17 wd:Q183; wdt:P115 ?venue. ?venue wdt:P625 ?at. {label} }}"
    )
    by_name = {r["name"]: r for r in rows}
    wanted = " ".join(json.dumps(n, ensure_ascii=False) + "@de" for n in {*GROUNDS.values()})
    rows = wikidata(
        f"SELECT DISTINCT ?name ?at WHERE {{ VALUES ?name {{ {wanted} }} ?venue rdfs:label|skos:altLabel ?name; wdt:P17 wd:Q183; wdt:P625 ?at. }}"
    )
    grounds = {}
    for row in rows:
        grounds.setdefault(row["name"], []).append(row)
    unclear = {n: [r["at"] for r in rows] for n, rows in grounds.items() if len(rows) > 1}
    if unclear:
        print("More than one place of this name, the first is used:", unclear)
    venues, missing = {}, []
    for name, q in sorted(teams.items()):
        if name in GROUNDS:
            row = grounds.get(GROUNDS[name], [None])[0]
        else:
            row = by_id.get(q) or by_name.get(name)
        if not row:
            missing.append(name)
            continue
        venue = GROUNDS.get(name) or row["venueLabel"]
        lon, lat = (round(float(x), 5) for x in row["at"][6:-1].split())
        venues[name] = [venue, lat, lon]
    write(ROOT / "data" / "venues.json", {"season": year, "source": "Wikidata, CC0", "venues": venues})
    print(f"{len(venues)} teams, without a ground: {', '.join(missing) or 'none'}")


if __name__ == "__main__":
    main()
