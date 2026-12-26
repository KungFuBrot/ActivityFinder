/// Choosing where to search.
library;

import 'package:material_ui/material_ui.dart';

import 'kinds.dart';
import 'settings.dart';
import 'spots.dart';
import 'texts.dart';
import 'ui.dart';

/// Lets the user find a town or use the phone's position. Returns null if nothing was chosen.
Future<Spot?> chooseSpot(BuildContext context, {required Towns towns, required Locate locate, bool europe = false}) => showModalBottomSheet<Spot>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  builder: (context) => Padding(
    padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
    child: ConstrainedBox(
      constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.7),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: SpotSearch(towns: towns, locate: locate, europe: europe, onChosen: (spot) => Navigator.pop(context, spot)),
      ),
    ),
  ),
);

class SpotSearch extends StatefulWidget {
  const SpotSearch({super.key, required this.towns, required this.locate, required this.onChosen, this.autofocus = false, this.europe = false});

  final Towns towns;
  final Locate locate;
  final ValueChanged<Spot> onChosen;
  final bool autofocus;

  /// Whether [towns] covers all of Europe.
  final bool europe;

  @override
  State<SpotSearch> createState() => _SpotSearchState();
}

class _SpotSearchState extends State<SpotSearch> {
  List<Town> _found = const [];
  bool _nothing = false, _locating = false;
  String? _problem;

  Future<void> _locate() async {
    final t = Texts.of(context);
    setState(() {
      _locating = true;
      _problem = null;
    });
    try {
      final at = await widget.locate(t);
      final town = widget.towns.nearest(at.lat, at.lon);
      if (mounted) widget.onChosen(Spot(town.name, at.lat, at.lon, state: town.state));
    } on NoPosition catch (e) {
      if (mounted) setState(() => _problem = e.message);
    } on Object catch (e) {
      debugPrint('position: $e');
      if (mounted) setState(() => _problem = t('Der Standort ist gerade nicht zu finden. Gib einfach deinen Ort ein.', 'The position cannot be found right now. Just enter your town.'));
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  void _search(String text) {
    final found = widget.towns.search(text);
    setState(() {
      _found = found;
      _nothing = found.isEmpty && text.trim().length > 2;
    });
  }

  @override
  Widget build(BuildContext context) {
    final t = Texts.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FilledButton.icon(
          onPressed: _locating ? null : _locate,
          icon: _locating ? const SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2.4)) : const Icon(Icons.my_location, size: 20),
          label: Text(t('Meinen Standort verwenden', 'Use my position')),
        ),
        if (_problem != null) Padding(padding: const EdgeInsets.only(top: 10), child: Text(_problem!, style: const TextStyle(color: Palette.accent, height: 1.4))),
        const SizedBox(height: 14),
        TextField(
          autofocus: widget.autofocus,
          onChanged: _search,
          onSubmitted: (_) {
            if (_found.isNotEmpty) widget.onChosen(_found.first.spot);
          },
          textInputAction: TextInputAction.search,
          decoration: InputDecoration(prefixIcon: const Icon(Icons.search), hintText: widget.europe ? t('Ort, Insel, See oder Region', 'Town, island, lake or region') : t('Ort oder Postleitzahl', 'Town or postal code')),
        ),
        if (_nothing) Padding(padding: const EdgeInsets.only(top: 14), child: Text(widget.europe ? t('Kein Ort mit diesem Namen gefunden.', 'No place of this name found.') : t('Kein Ort in Deutschland mit diesem Namen gefunden.', 'No town of this name found in Germany.'), style: mutedText)),
        for (final town in _found)
          ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 4),
            leading: Icon(town.region ? Icons.landscape_outlined : Icons.place_outlined, color: Palette.muted),
            title: Text(town.name),
            subtitle: Text(_about(town, t), style: mutedText),
            onTap: () => widget.onChosen(town.spot),
          ),
      ],
    );
  }

  /// "93047–93059 · Bayern" in Germany, "Venezia · Italien" elsewhere
  static String _about(Town town, Texts t) {
    final codes = town.codes.split(' ');
    final code = codes.length == 1 ? codes.first : '${codes.first}–${codes.last}';
    return [if (town.codes.isEmpty) town.local else code, _states[town.state] ?? countryName(town.country, t)].where((x) => x.isNotEmpty).join(' · ');
  }

  static const _states = {
    'BW': 'Baden-Württemberg', 'BY': 'Bayern', 'BE': 'Berlin', 'BB': 'Brandenburg', 'HB': 'Bremen', 'HH': 'Hamburg', 'HE': 'Hessen', 'MV': 'Mecklenburg-Vorpommern',
    'NI': 'Niedersachsen', 'NW': 'Nordrhein-Westfalen', 'RP': 'Rheinland-Pfalz', 'SL': 'Saarland', 'SN': 'Sachsen', 'ST': 'Sachsen-Anhalt', 'SH': 'Schleswig-Holstein', 'TH': 'Thüringen', //
  };
}

/// Place and radius in one line; a tap changes them.
class SpotBar extends StatelessWidget {
  const SpotBar({super.key, required this.spot, required this.radius, required this.onSpot, required this.onRadius, this.radii = Settings.radii});

  final Spot spot;
  final int radius;
  final VoidCallback onSpot;
  final ValueChanged<int> onRadius;
  final List<int> radii;

  @override
  Widget build(BuildContext context) {
    final t = Texts.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
      child: Row(
        children: [
          Expanded(
            child: Material(
              color: Palette.surface,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: const BorderSide(color: Palette.border)),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: onSpot,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
                  child: Row(
                    children: [
                      const Icon(Icons.place, size: 20, color: Palette.accent),
                      const SizedBox(width: 8),
                      Expanded(child: Text(spot.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600), semanticsLabel: t('Ort ändern: ${spot.name}', 'Change place: ${spot.name}'))),
                      const Icon(Icons.expand_more, size: 20, color: Palette.muted),
                    ],
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          PopupMenuButton<int>(
            tooltip: t('Umkreis', 'Radius'),
            color: Palette.raised,
            initialValue: radius,
            onSelected: onRadius,
            itemBuilder: (_) => [for (final r in radii) PopupMenuItem(value: r, child: Text('$r km'))],
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
              decoration: BoxDecoration(color: Palette.surface, borderRadius: BorderRadius.circular(12), border: Border.all(color: Palette.border)),
              child: Row(children: [Text('$radius km', style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600)), const SizedBox(width: 4), const Icon(Icons.expand_more, size: 20, color: Palette.muted)]),
            ),
          ),
        ],
      ),
    );
  }
}
