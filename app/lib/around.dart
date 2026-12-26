/// What the pages about the surroundings have in common: the chosen place, loading, and what to say when something is missing.
library;

import 'package:material_ui/material_ui.dart';

import 'data.dart';
import 'settings.dart';
import 'spot_sheet.dart';
import 'spots.dart';
import 'texts.dart';
import 'ui.dart';

/// Everything the pages need, handed down from [main].
class Services {
  Services({required this.data, required this.settings, required this.towns, required this.locate, Future<Towns> Function()? europe}) : _loadEurope = europe ?? (() => Towns.loadEurope(towns));

  final AppData data;
  final Settings settings;
  final Towns towns;
  final Locate locate;
  final Future<Towns> Function() _loadEurope;

  /// Towns, islands, lakes and regions in all of Europe; loaded once, when first needed.
  late final Future<Towns> europe = _loadEurope();

  Future<void> changeSpot(BuildContext context) async {
    final spot = await chooseSpot(context, towns: towns, locate: locate);
    if (spot != null) settings.search(spot: spot);
  }

  /// Loads again and says so if that is not possible.
  Future<void> refresh(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    final offline = Texts.of(context)('Keine Verbindung. Du siehst die zuletzt geladenen Daten.', 'No connection. You see the data loaded last.');
    if (!await data.refresh(settings.spot, settings.radius) || data.offline) messenger.showSnackBar(SnackBar(content: Text(offline)));
  }
}

/// A list around the chosen place. Asks for the place first, then loads, then calls [builder] for the content.
class AroundHere extends StatefulWidget {
  const AroundHere({super.key, required this.services, required this.builder, this.header});

  final Services services;

  /// Fixed rows below the place, such as filters.
  final List<Widget> Function(BuildContext context, Spot spot)? header;
  final List<Widget> Function(BuildContext context, Spot spot) builder;

  @override
  State<AroundHere> createState() => _AroundHereState();
}

class _AroundHereState extends State<AroundHere> with AutomaticKeepAliveClientMixin {
  (Spot, int)? _asked;
  bool _failed = false;

  Settings get _settings => widget.services.settings;
  AppData get _data => widget.services.data;

  @override
  bool get wantKeepAlive => true;

  Future<void> _load() async {
    final spot = _settings.spot;
    if (spot == null) return;
    final wanted = _asked = (spot, _settings.radius);
    _failed = false;
    final fine = await _data.loadAround(spot, _settings.radius);
    if (mounted && _asked == wanted) setState(() => _failed = !fine);
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final t = Texts.of(context);
    return ListenableBuilder(
      listenable: Listenable.merge([_data, _settings]),
      builder: (context, _) {
        final spot = _settings.spot;
        if (spot == null) return _Welcome(widget.services);
        if (_asked != (spot, _settings.radius)) WidgetsBinding.instance.addPostFrameCallback((_) => _load());
        final ready = _data.isReady(spot, _settings.radius);
        return RefreshIndicator(
          onRefresh: () async {
            await widget.services.refresh(context);
            await _load();
          },
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              SliverToBoxAdapter(
                child: SpotBar(spot: spot, radius: _settings.radius, onSpot: () => widget.services.changeSpot(context), onRadius: (r) => _settings.search(radius: r)),
              ),
              if (widget.header != null) SliverToBoxAdapter(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: widget.header!(context, spot))),
              if (!ready)
                SliverToBoxAdapter(
                  child: _failed
                      ? EmptyNote(
                          icon: Icons.cloud_off,
                          title: t('Keine Verbindung', 'No connection'),
                          text: t('Für diese Gegend ist noch nichts auf dem Gerät gespeichert.', 'Nothing is stored on the device for this area yet.'),
                          action: t('Nochmal versuchen', 'Try again'),
                          onAction: () => setState(() => _asked = null),
                        )
                      : const Padding(padding: EdgeInsets.all(48), child: Center(child: CircularProgressIndicator())),
                )
              else
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
                  sliver: Builder(
                    builder: (context) {
                      final children = widget.builder(context, spot);
                      return SliverList.builder(itemCount: children.length, itemBuilder: (_, i) => children[i]);
                    },
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _Welcome extends StatelessWidget {
  const _Welcome(this.services);

  final Services services;

  @override
  Widget build(BuildContext context) {
    final t = Texts.of(context);
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 28, 20, 28),
      children: [
        const Center(child: SunMark(size: 84)),
        const SizedBox(height: 18),
        Text(t('Wo suchst du?', 'Where are you looking?'), textAlign: TextAlign.center, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w700)),
        const SizedBox(height: 8),
        Text(
          t('Dann siehst du, was heute in deiner Nähe los ist. Dein Ort bleibt auf dem Gerät.', 'Then you will see what is on near you today. Your place stays on the device.'),
          textAlign: TextAlign.center,
          style: mutedText.copyWith(fontSize: 15),
        ),
        const SizedBox(height: 22),
        SpotSearch(towns: services.towns, locate: services.locate, onChosen: (spot) => services.settings.search(spot: spot)),
      ],
    );
  }
}
