import 'package:material_ui/material_ui.dart';

import 'around.dart';
import 'cards.dart';
import 'data.dart';
import 'days.dart';
import 'kinds.dart';
import 'map_page.dart';
import 'spots.dart';
import 'texts.dart';
import 'ui.dart';

/// Events in a period, by day; and what runs for longer, such as exhibitions.
class Programme {
  Programme(Iterable<Near<Event>> events, When when, DateTime now, {String search = ''}) {
    final (first, last) = periodOf(when, now);
    final words = plain(search).split(' ').where((w) => w.isNotEmpty).toList();
    for (final near in events) {
      if (!words.every(near.item.searchText.contains)) continue;
      if (near.item.runsIn(first, last)) {
        running.add(near);
      } else if (near.item.next(first, last, now) case final date?) {
        dated.add((date, near));
      }
    }
    // By day, then what has a time, then by distance: the nearest things of a day come first.
    dated.sort((a, b) {
      final day = a.$1.substring(0, 10).compareTo(b.$1.substring(0, 10));
      return day != 0 ? day : a.$2.km.compareTo(b.$2.km);
    });
    running.sort((a, b) => a.km.compareTo(b.km));
  }

  final dated = <(String, Near<Event>)>[];
  final running = <Near<Event>>[];

  int get length => dated.length + running.length;
}

String whenName(When when, Texts t) => switch (when) {
  When.today => t('Heute', 'Today'),
  When.tomorrow => t('Morgen', 'Tomorrow'),
  When.weekend => t('Wochenende', 'Weekend'),
  When.week => t('7 Tage', '7 days'),
  When.all => t('Alle', 'All'),
};

List<Pin> pinsOf(Iterable<Near<Event>> events, AppData data) => [
  for (final e in events) (item: e.item, icon: e.item.kind.icon, color: e.item.kind.color, open: (context) => showEvent(context, e, data)),
];

class EventsPage extends StatefulWidget {
  const EventsPage({super.key, required this.services});

  final Services services;

  @override
  State<EventsPage> createState() => _EventsPageState();
}

class _EventsPageState extends State<EventsPage> {
  bool _places = false;
  When _when = When.week;
  final _kinds = <Kind>{};
  final _groups = <PlaceGroup>{};
  bool _indoors = false;
  String _search = '';
  bool _searching = false;
  final _field = TextEditingController();

  AppData get _data => widget.services.data;

  @override
  void dispose() {
    _field.dispose();
    super.dispose();
  }

  Programme _programme(Spot spot) => Programme(
    _data.eventsNear(spot, widget.services.settings.radius).where((e) => _kinds.isEmpty || _kinds.contains(e.item.kind)),
    _when,
    _data.now(),
    search: _search,
  );

  List<Near<Place>> _placeList(Spot spot) {
    final words = plain(_search).split(' ').where((w) => w.isNotEmpty);
    return _data
        .placesNear(spot, widget.services.settings.radius)
        .where((p) => (_groups.isEmpty ? p.item.kind != PlaceKind.spielplatz : _groups.contains(p.item.kind.group)) && (!_indoors || p.item.indoors) && words.every(p.item.searchText.contains))
        .toList();
  }

  void _openMap(Spot spot) {
    final t = Texts.of(context);
    final programme = _places ? null : _programme(spot);
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => MapPage(
          title: _places ? t('Aktivitäten', 'Activities') : t('Termine', 'Events'),
          spot: spot,
          radius: widget.services.settings.radius,
          pins: programme == null
              ? [for (final p in _placeList(spot)) (item: p.item, icon: p.item.kind.icon, color: p.item.kind.color, open: (c) => showPlace(c, p))]
              : pinsOf([for (final (_, e) in programme.dated) e, ...programme.running], _data),
        ),
      ),
    );
  }

  List<Widget> _header(BuildContext context, Spot spot) {
    final t = Texts.of(context);
    return [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
        child: Row(
          children: [
            Expanded(
              child: Choice<bool>(selected: _places, options: {false: t('Termine', 'Events'), true: t('Aktivitäten', 'Activities')}, onChanged: (v) => setState(() => _places = v)),
            ),
            const SizedBox(width: 4),
            IconButton(
              tooltip: t('Suchen', 'Search'),
              icon: Icon(_searching ? Icons.search_off : Icons.search),
              onPressed: () => setState(() {
                _searching = !_searching;
                _search = '';
                _field.clear();
              }),
            ),
            IconButton(tooltip: t('Auf der Karte', 'On the map'), icon: const Icon(Icons.map_outlined), onPressed: () => _openMap(spot)),
          ],
        ),
      ),
      if (_searching)
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
          child: TextField(
            controller: _field,
            autofocus: true,
            onChanged: (text) => setState(() => _search = text),
            decoration: InputDecoration(prefixIcon: const Icon(Icons.search), hintText: _places ? t('Name oder Art, z. B. Minigolf', 'Name or kind, e.g. mini golf') : t('Titel, Ort oder Veranstalter', 'Title, town or venue')),
          ),
        ),
      if (_places)
        PillRow(
          children: [
            Pill(t('Drinnen', 'Indoors'), icon: Icons.umbrella, color: Palette.rain, selected: _indoors, onTap: () => setState(() => _indoors = !_indoors)),
            for (final g in PlaceGroup.values)
              Pill(t(g.de, g.en), icon: g.icon, color: g.color, selected: _groups.contains(g), onTap: () => setState(() => _groups.contains(g) ? _groups.remove(g) : _groups.add(g))),
          ],
        )
      else ...[
        PillRow(children: [for (final w in When.values) Pill(whenName(w, t), selected: w == _when, onTap: () => setState(() => _when = w))]),
        const SizedBox(height: 8),
        PillRow(
          children: [
            for (final k in Kind.values)
              Pill(t(k.de, k.en), icon: k.icon, color: k.color, selected: _kinds.contains(k), onTap: () => setState(() => _kinds.contains(k) ? _kinds.remove(k) : _kinds.add(k))),
          ],
        ),
      ],
      const SizedBox(height: 10),
    ];
  }

  List<Widget> _events(BuildContext context, Spot spot) {
    final t = Texts.of(context), programme = _programme(spot), today = dayOf(_data.now());
    final few = !hasLocalSource(_data, spot, widget.services.settings.radius);
    return [
      if (programme.length == 0)
        EmptyNote(
          icon: Icons.event_busy,
          title: t('Nichts gefunden', 'Nothing found'),
          text: few ? null : t('Probier einen längeren Zeitraum, einen größeren Umkreis oder andere Bereiche.', 'Try a longer period, a larger radius or other kinds.'),
        ),
      if (few) CoverageNote(onPlaces: () => setState(() => _places = true)),
      if (programme.running.isNotEmpty)
        Panel(
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute<void>(builder: (_) => RunningPage(events: programme.running, data: _data)),
          ),
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              const IconPatch(Icons.date_range, Palette.rain, size: 38),
              const SizedBox(width: 13),
              Expanded(
                child: Text(
                  t('${programme.running.length} ${programme.running.length == 1 ? 'Angebot läuft' : 'Angebote laufen'} über längere Zeit, z. B. Ausstellungen', '${programme.running.length} ${programme.running.length == 1 ? 'thing is' : 'things are'} on for longer, such as exhibitions'),
                  style: const TextStyle(fontSize: 15, height: 1.35, fontWeight: FontWeight.w600),
                ),
              ),
              const Icon(Icons.chevron_right, color: Palette.muted),
            ],
          ),
        ),
      for (final (i, (date, near)) in programme.dated.indexed) ...[
        if (i == 0 || programme.dated[i - 1].$1.substring(0, 10) != date.substring(0, 10))
          Padding(padding: EdgeInsets.fromLTRB(2, i == 0 ? 6 : 14, 2, 10), child: Heading(t.dayTitle(date.substring(0, 10), today))),
        EventCard(near, date: date, data: _data),
      ],
    ];
  }

  List<Widget> _activities(BuildContext context, Spot spot) {
    final t = Texts.of(context), list = _placeList(spot);
    return [
      if (list.isEmpty)
        EmptyNote(icon: Icons.search_off, title: t('Nichts gefunden', 'Nothing found'), text: t('Probier einen größeren Umkreis oder andere Bereiche.', 'Try a larger radius or other kinds.')),
      for (final p in list) PlaceCard(p),
    ];
  }

  @override
  Widget build(BuildContext context) => AroundHere(services: widget.services, header: _header, builder: (context, spot) => _places ? _activities(context, spot) : _events(context, spot));
}

/// Whether an event calendar covers the area. League matches are there everywhere and do not count.
bool hasLocalSource(AppData data, Spot spot, int radius) => data.eventsNear(spot, radius).where((e) => e.item.source != 'li').take(5).length == 5;

/// Not every region gives its events away freely. Better to say so than to look empty.
class CoverageNote extends StatelessWidget {
  const CoverageNote({super.key, this.onPlaces});

  final VoidCallback? onPlaces;

  @override
  Widget build(BuildContext context) {
    final t = Texts.of(context);
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(t('Hier fehlt noch ein Veranstaltungskalender', 'No event calendar for this area yet'), style: titleText),
          const SizedBox(height: 6),
          Text(
            t(
              'Offene Daten gibt es bisher für Bayern, Berlin, Schleswig-Holstein, Teile von Rheinland-Pfalz, Köln, Neuss und Karlsruhe. Überall sonst siehst du nur Ligaspiele. Aktivitäten, Ideen und Camping gibt es in ganz Deutschland.',
              'So far there is open data for Bavaria, Berlin, Schleswig-Holstein, parts of Rhineland-Palatinate, Cologne, Neuss and Karlsruhe. Everywhere else you only see league matches. Activities, ideas and camping cover all of Germany.',
            ),
            style: mutedText,
          ),
          if (onPlaces != null)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: TextButton(style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 4)), onPressed: onPlaces, child: Text(t('Aktivitäten ansehen', 'See activities'))),
            ),
        ],
      ),
    );
  }
}

class RunningPage extends StatelessWidget {
  const RunningPage({super.key, required this.events, required this.data});

  final List<Near<Event>> events;
  final AppData data;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(Texts.of(context)('Läuft länger', 'On for longer'))),
    body: ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
      itemCount: events.length,
      itemBuilder: (_, i) => EventCard(events[i], data: data),
    ),
  );
}
