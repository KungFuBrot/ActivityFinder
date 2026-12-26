/// Cards for events, places and camp sites, and the sheets that open from them.
library;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import 'data.dart';
import 'days.dart';
import 'kinds.dart';
import 'texts.dart';
import 'ui.dart';

/// Icon left, two or three lines right; the same shape for everything in a list.
class ItemCard extends StatelessWidget {
  const ItemCard({super.key, required this.icon, required this.color, required this.title, required this.lines, this.tags = const [], this.km, this.about = false, required this.onTap});

  final IconData icon;
  final Color color;
  final String title;

  /// The first line stands out.
  final List<String> lines;
  final List<Widget> tags;
  final double? km;
  final bool about;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = Texts.of(context);
    final shown = lines.where((l) => l.isNotEmpty).toList();
    return Panel(
      onTap: onTap,
      padding: const EdgeInsets.all(14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          IconPatch(icon, color),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, height: 1.28), maxLines: 3, overflow: TextOverflow.ellipsis),
                for (final (i, line) in shown.indexed)
                  Padding(
                    padding: const EdgeInsets.only(top: 3),
                    child: Text(line, maxLines: 2, overflow: TextOverflow.ellipsis, style: i == 0 ? TextStyle(color: color, fontSize: 14, fontWeight: FontWeight.w600) : mutedText),
                  ),
                if (tags.isNotEmpty || km != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 9),
                    child: Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [if (km != null) Tag(!about ? t.distance(km!) : km! < 1 ? t('im Ort', 'in town') : '≈ ${t.distance(km!)}', icon: Icons.near_me), ...tags],
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class EventCard extends StatelessWidget {
  const EventCard(this.near, {super.key, this.date, required this.data});

  final Near<Event> near;

  /// The date this card stands for; without one it is something that runs for a while.
  final String? date;
  final AppData data;

  @override
  Widget build(BuildContext context) {
    final t = Texts.of(context), e = near.item;
    final later = date == null ? 0 : e.dates.where((d) => d.compareTo(date!) > 0).length;
    return ItemCard(
      icon: e.kind.icon,
      color: e.kind.color,
      title: e.name,
      lines: [
        if (date == null) t('bis ${t.longDate(e.span!.$2)}', 'until ${t.longDate(e.span!.$2)}') else t.time(date!),
        {e.venue, e.town}.where((x) => x.isNotEmpty).join(' · '),
      ],
      km: near.km,
      about: e.approximate,
      tags: [
        if (e.free) Tag(t('Kostenlos', 'Free'), color: Palette.good),
        if (e.family) Tag(t('Familie', 'Family'), color: Palette.kids),
        if (later > 0) Tag(t('+$later ${later == 1 ? 'Termin' : 'Termine'}', '+$later ${later == 1 ? 'date' : 'dates'}')),
      ],
      onTap: () => showEvent(context, near, data),
    );
  }
}

class PlaceCard extends StatelessWidget {
  const PlaceCard(this.near, {super.key});

  final Near<Place> near;

  @override
  Widget build(BuildContext context) {
    final t = Texts.of(context), p = near.item;
    return ItemCard(
      icon: p.kind.icon,
      color: p.kind.color,
      title: p.name,
      lines: [t(p.kind.de, p.kind.en), p.town],
      km: near.km,
      tags: [if (p.free) Tag(t('Kostenlos', 'Free'), color: Palette.good), if (p.indoors) Tag(t('Drinnen', 'Indoors'), color: Palette.rain)],
      onTap: () => showPlace(context, near),
    );
  }
}

class CampCard extends StatelessWidget {
  const CampCard(this.near, {super.key, required this.data, this.showDistance = true});

  final Near<Camp> near;
  final AppData data;
  final bool showDistance;

  @override
  Widget build(BuildContext context) {
    final t = Texts.of(context), c = near.item;
    return ItemCard(
      icon: campIcon(c),
      color: campColor(c),
      title: c.name,
      lines: [campKind(c, t), campPlace(c, t)],
      km: showDistance ? near.km : null,
      tags: [
        if (c.free) Tag(t('Kostenlos', 'Free'), color: Palette.good),
        for (final e in [Equipment.power, Equipment.showers, Equipment.internet, Equipment.dogs])
          if (c.equipment.contains(e)) Tag(t(e.de, e.en), icon: e.icon),
      ],
      onTap: () => showCamp(context, near, data, showDistance: showDistance),
    );
  }
}

/// "Regensburg", but "Bardolino, Italien"
String campPlace(Camp c, Texts t) => [c.town, if (c.country != 'DE') countryName(c.country, t)].where((x) => x.isNotEmpty).join(', ');
IconData campIcon(Camp c) => c.pitch ? Icons.rv_hookup : Icons.cabin;
Color campColor(Camp c) => c.pitch ? Palette.rain : const Color(0xFF8ED06C);
String campKind(Camp c, Texts t) {
  final kind = c.pitch ? t('Wohnmobil-Stellplatz', 'Motorhome pitch') : (c.simple ? t('Einfacher Lagerplatz', 'Basic camp ground') : t('Campingplatz', 'Camp site'));
  return c.stars == null ? kind : '$kind, ${c.stars} ${c.stars == 1 ? t('Stern', 'star') : t('Sterne', 'stars')}';
}

// ---------------------------------------------------------------- sheets

Future<void> _sheet(BuildContext context, Widget child) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  builder: (context) => SheetBody(done: Texts.of(context)('Fertig', 'Done'), child: child),
);

class _Header extends StatelessWidget {
  const _Header(this.icon, this.color, this.kind, this.title);

  final IconData icon;
  final Color color;
  final String kind, title;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        IconPatch(icon, color, size: 52),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(kind, style: TextStyle(color: color, fontSize: 14, fontWeight: FontWeight.w600)),
              const SizedBox(height: 2),
              Semantics(header: true, child: Text(title, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700, height: 1.25))),
            ],
          ),
        ),
      ],
    ),
  );
}

class _Fact extends StatelessWidget {
  const _Fact(this.icon, this.text);

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(padding: const EdgeInsets.only(top: 1), child: Icon(icon, size: 20, color: Palette.muted)),
        const SizedBox(width: 12),
        Expanded(child: Text(text, style: const TextStyle(fontSize: 15, height: 1.45))),
      ],
    ),
  );
}

class _Actions extends StatelessWidget {
  const _Actions({required this.item, this.url, this.phone = ''});

  final Located item;
  final String? url;
  final String phone;

  @override
  Widget build(BuildContext context) {
    final t = Texts.of(context);
    final number = phone.replaceAll(RegExp(r'[^\d+]'), '');
    Widget button(IconData icon, String text, VoidCallback onTap) => OutlinedButton.icon(
      onPressed: onTap,
      icon: Icon(icon, size: 19),
      label: Text(text),
      style: OutlinedButton.styleFrom(minimumSize: const Size(0, 46), foregroundColor: Palette.text, iconColor: Palette.accent),
    );
    return Padding(
      padding: const EdgeInsets.only(top: 6, bottom: 8),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          if (url != null) button(Icons.open_in_new, 'Website', () => openLink(context, url!)),
          button(Icons.directions, t('Auf der Karte', 'On the map'), () => openMap(context, item)),
          if (number.length > 5) button(Icons.call, t('Anrufen', 'Call'), () => _open(context, Uri(scheme: 'tel', path: number))),
        ],
      ),
    );
  }
}

Future<void> _open(BuildContext context, Uri uri) async {
  final messenger = ScaffoldMessenger.of(context);
  final failed = Texts.of(context)('Dafür gibt es auf diesem Gerät keine App.', 'There is no app for this on this device.');
  var opened = false;
  try {
    opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
  } on Object {
    opened = false;
  }
  if (!opened) messenger.showSnackBar(SnackBar(content: Text(failed)));
}

/// In the phone's own map app, whichever that is; from there it is one step to the route.
Future<void> openMap(BuildContext context, Located item) {
  final at = '${item.lat},${item.lon}';
  if (kIsWeb) return openLink(context, 'https://www.openstreetmap.org/?mlat=${item.lat}&mlon=${item.lon}#map=16/${item.lat}/${item.lon}');
  return _open(context, Uri.parse('geo:$at?q=$at(${Uri.encodeComponent(item.name)})'));
}

Future<void> showEvent(BuildContext context, Near<Event> near, AppData data) {
  final t = Texts.of(context), e = near.item, today = dayOf(data.now());
  final source = data.index?.sources[e.source];
  final dates = e.dates.where((d) => d.substring(0, 10).compareTo(today) >= 0).toList();
  const most = 8;
  return _sheet(
    context,
    Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _Header(e.kind.icon, e.kind.color, t(e.kind.de, e.kind.en), e.name),
        if (e.span case (final from, final to))
          _Fact(Icons.event, from.compareTo(today) > 0 ? '${t.longDate(from)} ${t('bis', 'to')} ${t.longDate(to)}' : t('Läuft bis ${t.longDate(to)}', 'On until ${t.longDate(to)}'))
        else
          _Fact(
            Icons.event,
            [
              for (final d in dates.take(most)) [t.dayTitle(d.substring(0, 10), today), t.time(d)].where((x) => x.isNotEmpty).join(', '),
              if (dates.length > most) t('und ${dates.length - most} weitere Termine', 'and ${dates.length - most} more dates'),
            ].join('\n'),
          ),
        _Fact(
          Icons.place_outlined,
          [
            {e.venue, e.town}.where((x) => x.isNotEmpty).join(', '),
            if (e.approximate && near.km < 1) t('im gewählten Ort', 'in the chosen town') else if (e.approximate) t('etwa ${t.distance(near.km)} entfernt, die genaue Stelle ist nicht bekannt', 'about ${t.distance(near.km)} away, the exact spot is not known') else t('${t.distance(near.km)} entfernt', '${t.distance(near.km)} away'),
          ].join('\n'),
        ),
        if (e.free) _Fact(Icons.savings_outlined, t('Eintritt frei', 'Free admission')),
        if (e.text.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 4, bottom: 8), child: Text(e.text, style: const TextStyle(fontSize: 15, height: 1.5))),
        _Actions(item: e, url: e.url),
        if (source != null)
          Text(
            '${t('Quelle', 'Source')}: ${source.name}, ${e.credit.isEmpty ? source.licence : e.credit}. ${t('Bitte prüfe vor dem Losfahren, ob der Termin noch gilt.', 'Please check that the date still holds before you set off.')}',
            style: mutedText.copyWith(fontSize: 12.5),
          ),
      ],
    ),
  );
}

Future<void> showPlace(BuildContext context, Near<Place> near) {
  final t = Texts.of(context), p = near.item;
  return _sheet(
    context,
    Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _Header(p.kind.icon, p.kind.color, t(p.kind.de, p.kind.en), p.name),
        _Fact(Icons.place_outlined, [p.town, t('${t.distance(near.km)} entfernt', '${t.distance(near.km)} away')].where((x) => x.isNotEmpty).join('\n')),
        if (p.hours.isNotEmpty) _Fact(Icons.schedule, t.hours(p.hours)),
        if (p.free) _Fact(Icons.savings_outlined, t('Eintritt frei', 'Free admission')),
        if (p.wheelchair) _Fact(Icons.accessible, t('Für Rollstühle geeignet', 'Suitable for wheelchairs')),
        _Actions(item: p, url: p.url),
        _OsmNote(t('Öffnungszeiten können sich geändert haben.', 'Opening hours may have changed.')),
      ],
    ),
  );
}

Future<void> showCamp(BuildContext context, Near<Camp> near, AppData data, {bool showDistance = true}) async {
  final c = await data.wholeCamp(near.item);
  if (!context.mounted) return;
  final t = Texts.of(context);
  await _sheet(
    context,
    Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _Header(campIcon(c), campColor(c), campKind(c, t), c.name),
        _Fact(Icons.place_outlined, [[c.street, campPlace(c, t)].where((x) => x.isNotEmpty).join(', '), if (showDistance) t('${t.distance(near.km)} entfernt', '${t.distance(near.km)} away')].join('\n')),
        if (c.hours.isNotEmpty) _Fact(Icons.schedule, t.hours(c.hours)),
        if (c.free) _Fact(Icons.savings_outlined, t('Kostenlos', 'Free of charge')) else if (c.charge.isNotEmpty) _Fact(Icons.payments_outlined, c.charge),
        if (c.capacity != null) _Fact(Icons.grid_view, t('${c.capacity} Plätze', '${c.capacity} pitches')),
        if (c.phone.isNotEmpty) _Fact(Icons.call_outlined, c.phone),
        if (c.equipment.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 4, bottom: 10),
            child: Wrap(spacing: 7, runSpacing: 7, children: [for (final e in c.equipment) Tag(t(e.de, e.en), icon: e.icon, color: Palette.text)]),
          ),
        _Actions(item: c, url: c.url, phone: c.phone),
        _OsmNote(t('Was hier fehlt, kann es trotzdem geben. Freie Plätze bitte direkt anfragen.', 'What is missing here may still exist. Please ask the site about vacancies.')),
      ],
    ),
  );
}

class _OsmNote extends StatelessWidget {
  const _OsmNote(this.text);

  final String text;

  @override
  Widget build(BuildContext context) =>
      Text('${Texts.of(context)('Quelle: OpenStreetMap-Mitwirkende, ODbL.', 'Source: OpenStreetMap contributors, ODbL.')} $text', style: mutedText.copyWith(fontSize: 12.5));
}
