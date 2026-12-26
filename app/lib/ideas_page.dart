import 'package:material_ui/material_ui.dart';

import 'around.dart';
import 'cards.dart';
import 'data.dart';
import 'days.dart';
import 'events_page.dart';
import 'ideas.dart';
import 'kinds.dart';
import 'spots.dart';
import 'texts.dart';
import 'ui.dart';
import 'weather.dart';

/// Ideas for today that suit the weather, each with the nearest place for it.
class IdeasPage extends StatefulWidget {
  const IdeasPage({super.key, required this.services});

  final Services services;

  @override
  State<IdeasPage> createState() => _IdeasPageState();
}

class _IdeasPageState extends State<IdeasPage> {
  Company _company = Company.all;
  bool _free = false;
  int _round = 0;
  Spot? _asked;

  static const _shown = 8;

  AppData get _data => widget.services.data;

  @override
  Widget build(BuildContext context) => AroundHere(
    services: widget.services,
    header: (context, spot) {
      final t = Texts.of(context);
      if (_asked != spot) {
        _asked = spot;
        WidgetsBinding.instance.addPostFrameCallback((_) => _data.loadWeather(spot));
      }
      return [
        PillRow(
          children: [
            for (final c in Company.values) Pill(t(c.de, c.en), selected: c == _company, onTap: () => setState(() => _company = c)),
            Pill(t('Kostenlos', 'Free'), icon: Icons.savings_outlined, color: Palette.good, selected: _free, onTap: () => setState(() => _free = !_free)),
          ],
        ),
        const SizedBox(height: 12),
      ];
    },
    builder: (context, spot) {
      final t = Texts.of(context), now = _data.now(), weather = _data.weatherAt(spot), outlook = weather?.today(now);
      final fitting = ideasFor(now: now, weather: outlook, company: _company, round: _round).where((i) => !_free || i.free).toList();
      final places = _data.placesNear(spot, widget.services.settings.radius);
      final tonight = Programme(_data.eventsNear(spot, widget.services.settings.radius).where((e) => (!_free || e.item.free) && (_company != Company.kids || e.item.family)), When.today, now)
          .dated
          .where((e) => e.$1.length == 10 || e.$1.compareTo(stampOf(now)) >= 0) // nothing that has already begun
          .take(3)
          .toList();
      return [
        if (outlook != null) _WeatherPanel(outlook, tomorrow: weather!.onDay(plusDays(dayOf(now), 1)), evening: now.hour >= 17),
        if (tonight.isNotEmpty) ...[
          Padding(padding: const EdgeInsets.fromLTRB(2, 6, 2, 10), child: Heading(t('Heute in deiner Nähe', 'Near you today'))),
          for (final (date, near) in tonight) EventCard(near, date: date, data: _data),
        ],
        Padding(
          padding: const EdgeInsets.fromLTRB(2, 6, 0, 6),
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Heading(t('Ideen für heute', 'Ideas for today')),
              TextButton.icon(onPressed: () => setState(() => _round++), icon: const Icon(Icons.casino_outlined, size: 19), label: Text(t('Neu mischen', 'Shuffle'))),
            ],
          ),
        ),
        if (fitting.isEmpty) EmptyNote(icon: Icons.lightbulb_outline, title: t('Dazu passt heute nichts', 'Nothing fits today'), text: t('Nimm einen Filter heraus.', 'Remove a filter.')),
        for (final idea in fitting.take(_shown)) IdeaCard(idea, near: places.where((p) => idea.places.contains(p.item.kind) && (idea.setting != Setting.inside || idea.places.first != PlaceKind.bad || p.item.indoors)).firstOrNull),
      ];
    },
  );
}

class _WeatherPanel extends StatelessWidget {
  const _WeatherPanel(this.outlook, {required this.tomorrow, required this.evening});

  final Outlook outlook;
  final Outlook? tomorrow;
  final bool evening;

  @override
  Widget build(BuildContext context) {
    final t = Texts.of(context);
    final advice = outlook.snowy
        ? t('Schnee! Heute lohnt es sich draußen.', 'Snow! Today it is worth going out.')
        : outlook.wet
        ? t('Eher etwas für drinnen.', 'Better something indoors.')
        : outlook.high >= 28
        ? t('Heiß. Wasser oder Schatten suchen.', 'Hot. Look for water or shade.')
        : outlook.high >= 15
        ? t('Gutes Wetter für draußen.', 'Good weather for going out.')
        : outlook.high >= 5
        ? t('Trocken. Mit Jacke gut für draußen.', 'Dry. Good for going out with a jacket.')
        : t('Kalt. Warm anziehen oder drinnen bleiben.', 'Cold. Wrap up or stay in.');
    return Panel(
      child: Row(
        children: [
          IconPatch(outlook.sky.icon, outlook.sky.color, size: 54),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${evening ? t('Heute Abend', 'This evening') : t('Heute', 'Today')}: ${outlook.text(t)}', style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w700, height: 1.3)),
                const SizedBox(height: 3),
                Text(advice, style: const TextStyle(fontSize: 14.5, height: 1.35)),
                if (tomorrow != null) Padding(padding: const EdgeInsets.only(top: 3), child: Text('${t('Morgen', 'Tomorrow')}: ${tomorrow!.text(t)}', style: mutedText)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class IdeaCard extends StatelessWidget {
  const IdeaCard(this.idea, {super.key, this.near});

  final Idea idea;
  final Near<Place>? near;

  @override
  Widget build(BuildContext context) {
    final t = Texts.of(context), color = switch (idea.setting) {
      Setting.outside => const Color(0xFF8ED06C),
      Setting.inside => Palette.rain,
      Setting.home => Palette.accent,
    };
    final hours = idea.minutes / 60, whole = hours == hours.roundToDouble();
    // 90 minutes are "1,5 Std.", but 75 stay 75 minutes.
    final length = idea.minutes < 60 || idea.minutes % 30 != 0 ? '${idea.minutes} min' : '${whole ? hours.round() : t.decimal(hours)} ${t('Std.', 'h')}';
    return Panel(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              IconPatch(idea.icon, color),
              const SizedBox(width: 13),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(t(idea.de, idea.en), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, height: 1.28)),
                    const SizedBox(height: 4),
                    Text(t(idea.textDe, idea.textEn), style: const TextStyle(fontSize: 14.5, height: 1.42, color: Color(0xFFCDD2DD))),
                    const SizedBox(height: 9),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        Tag(switch (idea.setting) {
                          Setting.outside => t('Draußen', 'Outdoors'),
                          Setting.inside => t('Unter Dach', 'Under a roof'),
                          Setting.home => t('Zu Hause', 'At home'),
                        }, color: color),
                        Tag(t('etwa $length', 'about $length'), icon: Icons.schedule),
                        if (idea.free) Tag(t('Kostenlos', 'Free'), color: Palette.good),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (near case final near?)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Material(
                color: Palette.raised,
                borderRadius: BorderRadius.circular(11),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () => showPlace(context, near),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
                    child: Row(
                      children: [
                        const Icon(Icons.near_me, size: 18, color: Palette.accent),
                        const SizedBox(width: 9),
                        Expanded(child: Text('${near.item.name}, ${t.distance(near.km)}', maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14.5))),
                        const Icon(Icons.chevron_right, size: 20, color: Palette.muted),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
