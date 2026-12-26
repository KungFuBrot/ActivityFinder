import 'package:material_ui/material_ui.dart';

import 'around.dart';
import 'cards.dart';
import 'data.dart';
import 'days.dart';
import 'events_page.dart';
import 'kinds.dart';
import 'map_page.dart';
import 'spots.dart';
import 'streaming_page.dart';
import 'texts.dart';
import 'ui.dart';

/// For families: events for children, trips, and something to watch for the sofa.
class FamilyPage extends StatefulWidget {
  const FamilyPage({super.key, required this.services, required this.onStreaming});

  final Services services;

  /// Opens the streaming page with the list for children.
  final VoidCallback onStreaming;

  @override
  State<FamilyPage> createState() => _FamilyPageState();
}

class _FamilyPageState extends State<FamilyPage> {
  bool _trips = false;
  When _when = When.weekend;
  final _kinds = <PlaceKind>{};
  bool _indoors = false, _free = false;

  AppData get _data => widget.services.data;
  int get _radius => widget.services.settings.radius;

  Programme _programme(Spot spot) => Programme(_data.eventsNear(spot, _radius).where((e) => e.item.family && (!_free || e.item.free)), _when, _data.now());

  List<Near<Place>> _placeList(Spot spot) => _data
      .placesNear(spot, _radius)
      .where((p) => (_kinds.isEmpty ? PlaceKind.family.contains(p.item.kind) && p.item.kind != PlaceKind.spielplatz : _kinds.contains(p.item.kind)) && (!_indoors || p.item.indoors))
      .toList();

  void _openMap(Spot spot) {
    final t = Texts.of(context);
    final programme = _trips ? null : _programme(spot);
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => MapPage(
          title: _trips ? t('Ausflugsziele', 'Trips') : t('Für Kinder', 'For children'),
          spot: spot,
          radius: _radius,
          pins: programme == null
              ? [for (final p in _placeList(spot)) (item: p.item, icon: p.item.kind.icon, color: p.item.kind.color, open: (c) => showPlace(c, p))]
              : pinsOf([for (final (_, e) in programme.dated) e, ...programme.running], _data),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => AroundHere(
    services: widget.services,
    header: (context, spot) {
      final t = Texts.of(context);
      return [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
          child: Row(
            children: [
              Expanded(child: Choice<bool>(selected: _trips, options: {false: t('Für Kinder', 'For children'), true: t('Ausflugsziele', 'Trips')}, onChanged: (v) => setState(() => _trips = v))),
              const SizedBox(width: 4),
              IconButton(tooltip: t('Auf der Karte', 'On the map'), icon: const Icon(Icons.map_outlined), onPressed: () => _openMap(spot)),
            ],
          ),
        ),
        if (_trips)
          PillRow(
            children: [
              Pill(t('Bei Regen', 'When it rains'), icon: Icons.umbrella, color: Palette.rain, selected: _indoors, onTap: () => setState(() => _indoors = !_indoors)),
              for (final k in PlaceKind.family)
                Pill(t(k.de, k.en), icon: k.icon, color: k.color, selected: _kinds.contains(k), onTap: () => setState(() => _kinds.contains(k) ? _kinds.remove(k) : _kinds.add(k))),
            ],
          )
        else
          PillRow(
            children: [
              for (final w in When.values) Pill(whenName(w, t), selected: w == _when, onTap: () => setState(() => _when = w)),
              Pill(t('Kostenlos', 'Free'), icon: Icons.savings_outlined, color: Palette.good, selected: _free, onTap: () => setState(() => _free = !_free)),
            ],
          ),
        const SizedBox(height: 10),
      ];
    },
    builder: (context, spot) {
      final t = Texts.of(context), today = dayOf(_data.now());
      if (_trips) {
        final list = _placeList(spot);
        return [
          if (list.isEmpty) EmptyNote(icon: Icons.search_off, title: t('Nichts gefunden', 'Nothing found'), text: t('Probier einen größeren Umkreis oder andere Ziele.', 'Try a larger radius or other kinds.')),
          for (final p in list) PlaceCard(p),
        ];
      }
      final programme = _programme(spot);
      final few = !hasLocalSource(_data, spot, _radius);
      return [
        if (programme.length == 0)
          EmptyNote(
            icon: Icons.child_care,
            title: t('Gerade nichts für Kinder gefunden', 'Nothing for children found right now'),
            text: t('Schau bei den Ausflugszielen, die gibt es überall.', 'Have a look at the trips, they are everywhere.'),
            action: t('Ausflugsziele zeigen', 'Show trips'),
            onAction: () => setState(() => _trips = true),
          ),
        if (few) const CoverageNote(),
        for (final (i, (date, near)) in programme.dated.indexed) ...[
          if (i == 0 || programme.dated[i - 1].$1.substring(0, 10) != date.substring(0, 10))
            Padding(padding: EdgeInsets.fromLTRB(2, i == 0 ? 2 : 14, 2, 10), child: Heading(t.dayTitle(date.substring(0, 10), today))),
          EventCard(near, date: date, data: _data),
        ],
        if (programme.running.isNotEmpty) ...[
          Padding(padding: const EdgeInsets.fromLTRB(2, 14, 2, 10), child: Heading(t('Läuft länger', 'On for longer'))),
          for (final e in programme.running) EventCard(e, data: _data),
        ],
        SofaPanel(data: _data, onOpen: widget.onStreaming),
      ];
    },
  );
}
