import 'package:material_ui/material_ui.dart';

import 'around.dart';
import 'data.dart';
import 'texts.dart';
import 'ui.dart';

/// The list for children on the streaming website.
const kidsChart = 'kinder';

/// The streaming website as a page of the app: the most popular films and series of each service.
class StreamingPage extends StatefulWidget {
  const StreamingPage({super.key, required this.services});

  final Services services;

  @override
  State<StreamingPage> createState() => StreamingPageState();
}

class StreamingPageState extends State<StreamingPage> with AutomaticKeepAliveClientMixin {
  String? _chart;
  bool _series = false, _failed = false;
  final _row = ScrollController();

  AppData get _data => widget.services.data;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _row.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _failed = false);
    final fine = await _data.loadStreaming();
    if (mounted && !fine) setState(() => _failed = true);
  }

  void show(String chart) => setState(() => _chart = chart);

  /// The website has emojis there; these look the same on every device.
  static const _icons = {'top': Icons.star, 'cosy': Icons.search, kidsChart: Icons.toys};

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final t = Texts.of(context);
    return ListenableBuilder(
      listenable: _data,
      builder: (context, _) {
        final streaming = _data.streaming;
        if (streaming == null) {
          return ListView(
            children: [
              if (_failed)
                EmptyNote(icon: Icons.cloud_off, title: t('Keine Verbindung', 'No connection'), text: t('Die Streaming-Charts konnten nicht geladen werden.', 'The streaming charts could not be loaded.'), action: t('Nochmal versuchen', 'Try again'), onAction: _load)
              else
                const Padding(padding: EdgeInsets.all(64), child: Center(child: CircularProgressIndicator())),
            ],
          );
        }
        final chart = streaming.chart(_chart ?? '') ?? streaming.charts.first;
        final keys = (_series ? chart.series : chart.movies).where(streaming.titles.containsKey).toList();
        return RefreshIndicator(
          onRefresh: () => widget.services.refresh(context),
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.only(top: 4, bottom: 12),
                  child: PillRow(
                    controller: _row,
                    children: [
                      for (final c in streaming.charts)
                        Pill(
                          c.name,
                          icon: c.collection ? _icons[c.id] ?? Icons.playlist_play : null,
                          selected: c.id == chart.id,
                          leading: c.logo == null ? null : ClipOval(child: Image.network('https://image.tmdb.org/t/p/w92${c.logo}', width: 30, height: 30, errorBuilder: (_, _, _) => const SizedBox(width: 6))),
                          onTap: () => show(c.id),
                        ),
                    ],
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                  child: Choice<bool>(selected: _series, options: {false: t('Filme', 'Films'), true: t('Serien', 'Series')}, onChanged: (v) => setState(() => _series = v)),
                ),
              ),
              if (chart.description.isNotEmpty) SliverToBoxAdapter(child: Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 14), child: Text(chart.description, style: mutedText))),
              if (keys.isEmpty) SliverToBoxAdapter(child: EmptyNote(icon: Icons.movie_outlined, title: t('Hier gibt es gerade nichts', 'Nothing here right now'))),
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                sliver: SliverLayoutBuilder(
                  builder: (context, box) {
                    // Three posters side by side on a phone, in the format 2:3 with room for the title below.
                    const gap = 12.0;
                    final count = (box.crossAxisExtent / 160).ceil().clamp(2, 12);
                    final width = (box.crossAxisExtent - gap * (count - 1)) / count;
                    return SliverGrid.builder(
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: count, crossAxisSpacing: gap, mainAxisSpacing: 14, mainAxisExtent: width * 1.5 + 8 + MediaQuery.textScalerOf(context).scale(56)),
                      itemCount: keys.length,
                      itemBuilder: (_, i) => PosterCard(streaming: streaming, id: keys[i], rank: i + 1, where: chart.available[keys[i]]),
                    );
                  },
                ),
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 26, 16, 28),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Image.asset('assets/tmdb.png', width: 140, semanticLabel: 'The Movie Database (TMDB)'),
                      const SizedBox(height: 10),
                      Text(
                        '${t('Stand', 'As of')}: ${t.longDate(streaming.date)}. ${t('Verfügbarkeit', 'Availability')}: JustWatch.\nThis product uses the TMDB API but is not endorsed or certified by TMDB.',
                        style: mutedText.copyWith(fontSize: 12.5),
                      ),
                      LinkButton(t('Als Website öffnen', 'Open as a website'), streamingSite),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class PosterCard extends StatelessWidget {
  const PosterCard({super.key, required this.streaming, required this.id, this.rank, this.where});

  final Streaming streaming;
  final String id;
  final int? rank;
  final List<String>? where;

  @override
  Widget build(BuildContext context) {
    final title = streaming.titles[id]!, t = Texts.of(context);
    Widget label(String text, {bool star = false}) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(color: const Color(0xB3000000), borderRadius: BorderRadius.circular(6)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (star) const Padding(padding: EdgeInsets.only(right: 3), child: Icon(Icons.star, size: 13)),
          Text(text, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
        ],
      ),
    );
    final below = where != null && where!.isNotEmpty ? where!.map(streaming.serviceName).join(', ') : (title.year?.toString() ?? '');
    return Semantics(
      button: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => _open(context, title, t),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AspectRatio(
              aspectRatio: 2 / 3,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Poster(title),
                    if (rank != null) Positioned(left: 6, top: 6, child: label('$rank')),
                    if (title.rating != null) Positioned(right: 6, bottom: 6, child: label(t.decimal(title.rating!), star: true)),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 6),
            Text(title.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, height: 1.25)),
            if (below.isNotEmpty) Text(below, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, color: where == null ? Palette.muted : const Color(0xFF90CEA1))),
          ],
        ),
      ),
    );
  }

  void _open(BuildContext context, Film title, Texts t) => showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (sheet) => SheetBody(
      done: t('Fertig', 'Done'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(borderRadius: BorderRadius.circular(10), child: SizedBox(width: 104, height: 156, child: Poster(title))),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title.name, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700, height: 1.25)),
                    const SizedBox(height: 6),
                    Text([if (title.year != null) '${title.year}', if (title.rating != null) t('Bewertung ${t.decimal(title.rating!)}', 'Rating ${t.decimal(title.rating!)}')].join(' · '), style: mutedText),
                    if (where != null && where!.isNotEmpty)
                      Padding(padding: const EdgeInsets.only(top: 10), child: Wrap(spacing: 6, runSpacing: 6, children: [for (final s in where!) Tag(streaming.serviceName(s), color: const Color(0xFF90CEA1))])),
                  ],
                ),
              ),
            ],
          ),
          if (title.overview.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 16), child: Text(title.overview, style: const TextStyle(fontSize: 15, height: 1.5))),
          if (title.url != null) Padding(padding: const EdgeInsets.only(top: 8), child: LinkButton(t('Mehr bei TMDB', 'More at TMDB'), title.url!)),
        ],
      ),
    ),
  );
}

class Poster extends StatelessWidget {
  const Poster(this.title, {super.key});

  final Film title;

  @override
  Widget build(BuildContext context) {
    final fallback = ColoredBox(
      color: Palette.raised,
      child: Center(child: Padding(padding: const EdgeInsets.all(8), child: Text(title.name, textAlign: TextAlign.center, maxLines: 4, overflow: TextOverflow.ellipsis, style: mutedText.copyWith(fontSize: 12.5)))),
    );
    if (title.poster == null) return fallback;
    return Image.network(
      title.image('w342'),
      fit: BoxFit.cover,
      excludeFromSemantics: true,
      loadingBuilder: (_, child, progress) => progress == null ? child : const ColoredBox(color: Palette.raised),
      errorBuilder: (_, _, _) => fallback,
    );
  }
}

/// A few titles for children, as a way to the streaming page.
class SofaPanel extends StatefulWidget {
  const SofaPanel({super.key, required this.data, required this.onOpen});

  final AppData data;
  final VoidCallback onOpen;

  @override
  State<SofaPanel> createState() => _SofaPanelState();
}

class _SofaPanelState extends State<SofaPanel> {
  @override
  void initState() {
    super.initState();
    widget.data.loadStreaming();
  }

  @override
  Widget build(BuildContext context) {
    final t = Texts.of(context), streaming = widget.data.streaming, chart = streaming?.chart(kidsChart);
    if (streaming == null || chart == null) return const SizedBox.shrink();
    final keys = [...chart.movies.take(4), ...chart.series.take(4)].where(streaming.titles.containsKey).toList();
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Panel(
        padding: const EdgeInsets.symmetric(vertical: 16),
        onTap: widget.onOpen,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  Expanded(child: Text(t('Für den Sofa-Nachmittag', 'For an afternoon on the sofa'), style: titleText)),
                  const Icon(Icons.chevron_right, color: Palette.muted),
                ],
              ),
            ),
            Padding(padding: const EdgeInsets.fromLTRB(16, 4, 16, 12), child: Text(t('Filme und Serien ab etwa 4 Jahren', 'Films and series from about age 4'), style: mutedText)),
            SizedBox(
              height: 135,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                itemCount: keys.length,
                separatorBuilder: (_, _) => const SizedBox(width: 10),
                itemBuilder: (_, i) => ClipRRect(borderRadius: BorderRadius.circular(10), child: SizedBox(width: 90, child: Poster(streaming.titles[keys[i]]!))),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
