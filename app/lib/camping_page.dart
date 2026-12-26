import 'package:material_ui/material_ui.dart';

import 'around.dart';
import 'cards.dart';
import 'data.dart';
import 'kinds.dart';
import 'map_page.dart';
import 'spot_sheet.dart';
import 'spots.dart';
import 'texts.dart';
import 'ui.dart';

enum CampKind { all, sites, pitches }

/// Finds camp sites and pitches for motorhomes in all of Europe, around any place or by name.
class CampingPage extends StatefulWidget {
  const CampingPage({super.key, required this.services});

  final Services services;

  @override
  State<CampingPage> createState() => _CampingPageState();
}

class _CampingPageState extends State<CampingPage> with AutomaticKeepAliveClientMixin {
  /// People look for camp sites elsewhere, so this page has a place of its own. It begins with the general one.
  Spot? _spot;
  int _radius = 50;
  CampKind _kind = CampKind.all;
  final _wanted = <Equipment>{};
  bool _tents = false, _free = false, _failed = false;

  /// What was loaded last: a place with its radius, or the names.
  Object? _asked;
  String _search = '';
  final _field = TextEditingController();

  AppData get _data => widget.services.data;
  Spot? get _around => _spot ?? widget.services.settings.spot;

  @override
  bool get wantKeepAlive => true;

  @override
  void dispose() {
    _field.dispose();
    super.dispose();
  }

  /// With a name all of Europe is searched, otherwise the surroundings.
  bool get _byName => plain(_search).length >= 3;

  Object? get _wantedNow => _byName
      ? 'names'
      : _around == null
      ? null
      : (_around, _radius);

  bool get _ready => _byName ? _data.campNames != null : _around == null || _data.campsReady(_around!, _radius);

  Future<void> _load() async {
    final wanted = _asked = _wantedNow;
    _failed = false;
    final fine = _byName ? await _data.loadCampNames() : _around == null || await _data.loadCamps(_around!, _radius);
    if (mounted && _asked == wanted) setState(() => _failed = !fine);
  }

  List<Near<Camp>> _list() {
    final spot = _around, words = plain(_search).split(' ').where((w) => w.isNotEmpty).toList();
    bool fits(Camp c) =>
          switch (_kind) {
            CampKind.all => true,
            CampKind.sites => !c.pitch,
            CampKind.pitches => c.pitch,
          } &&
          (!_tents || c.equipment.contains(Equipment.tents)) &&
          (!_free || c.free) &&
          c.equipment.containsAll(_wanted) &&
          (!_byName || words.every(c.searchText.contains));
    if (!_byName) return spot == null ? const [] : [for (final c in _data.campsNear(spot, _radius)) if (fits(c.item)) c];
    final found = (_data.campNames ?? const <Camp>[]).where(fits);
    return spot == null ? [for (final c in found) Near(c, 0)] : AppData.within(found, spot, 10000);
  }

  Future<void> _change() async {
    final towns = await widget.services.europe;
    if (!mounted) return;
    final spot = await chooseSpot(context, towns: towns, locate: widget.services.locate, europe: true);
    if (spot != null) {
      setState(() {
        _spot = spot;
        if (spot.wide && _radius < 100) _radius = 100;
        _search = '';
        _field.clear();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final t = Texts.of(context);
    return ListenableBuilder(
      listenable: Listenable.merge([_data, widget.services.settings]),
      builder: (context, _) {
        final spot = _around, list = _list();
        if (_asked != _wantedNow) WidgetsBinding.instance.addPostFrameCallback((_) => _load());
        return CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (spot == null)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
                      child: FilledButton.icon(onPressed: _change, icon: const Icon(Icons.place, size: 20), label: Text(t('Ort wählen', 'Choose a place'))),
                    )
                  else
                    SpotBar(spot: spot, radius: _radius, onSpot: _change, onRadius: (r) => setState(() => _radius = r), radii: const [10, 25, 50, 100, 200]),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 8, 10),
                    child: Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _field,
                            onChanged: (text) => setState(() => _search = text),
                            textInputAction: TextInputAction.search,
                            decoration: InputDecoration(
                              isDense: true,
                              prefixIcon: const Icon(Icons.search),
                              hintText: t('Name, europaweit', 'Name, all of Europe'),
                              suffixIcon: _search.isEmpty
                                  ? null
                                  : IconButton(
                                      tooltip: t('Leeren', 'Clear'),
                                      icon: const Icon(Icons.close),
                                      onPressed: () => setState(() {
                                        _search = '';
                                        _field.clear();
                                      }),
                                    ),
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: t('Auf der Karte', 'On the map'),
                          icon: const Icon(Icons.map_outlined),
                          onPressed: () => Navigator.push(
                            context,
                            MaterialPageRoute<void>(
                              builder: (_) => MapPage(
                                title: 'Camping',
                                spot: _byName ? null : spot,
                                radius: _radius,
                                pins: [for (final c in list) (item: c.item, icon: campIcon(c.item), color: campColor(c.item), open: (context) => showCamp(context, c, _data, showDistance: spot != null))],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                    child: Choice<CampKind>(
                      selected: _kind,
                      options: {CampKind.all: t('Alle', 'All'), CampKind.sites: t('Campingplätze', 'Camp sites'), CampKind.pitches: t('Stellplätze', 'Motorhome')},
                      onChanged: (k) => setState(() => _kind = k),
                    ),
                  ),
                  PillRow(
                    children: [
                      Pill(t('Zelte', 'Tents'), icon: Equipment.tents.icon, selected: _tents, onTap: () => setState(() => _tents = !_tents)),
                      for (final e in Equipment.filters)
                        Pill(t(e.de, e.en), icon: e.icon, selected: _wanted.contains(e), onTap: () => setState(() => _wanted.contains(e) ? _wanted.remove(e) : _wanted.add(e))),
                      Pill(t('Kostenlos', 'Free'), icon: Icons.savings_outlined, color: Palette.good, selected: _free, onTap: () => setState(() => _free = !_free)),
                    ],
                  ),
                  const SizedBox(height: 12),
                  if (!_ready)
                    _failed
                        ? EmptyNote(icon: Icons.cloud_off, title: t('Keine Verbindung', 'No connection'), action: t('Nochmal versuchen', 'Try again'), onAction: () => setState(() => _asked = null))
                        : const Padding(padding: EdgeInsets.all(48), child: Center(child: CircularProgressIndicator()))
                  else if (list.isEmpty)
                    EmptyNote(
                      icon: Icons.cabin,
                      title: spot == null && !_byName ? t('Wohin soll es gehen?', 'Where do you want to go?') : t('Kein Platz gefunden', 'No site found'),
                      text: spot == null && !_byName
                          ? t('Wähle einen Ort, eine Insel oder eine Region in Europa, oder suche nach dem Namen eines Platzes.', 'Choose a town, an island or a region in Europe, or search for the name of a site.')
                          : t('Probier einen größeren Umkreis oder nimm einen Filter heraus. Ausstattung ist nicht bei allen Plätzen eingetragen.', 'Try a larger radius or remove a filter. Not all sites have their equipment on record.'),
                    )
                  else
                    Padding(
                      padding: const EdgeInsets.fromLTRB(18, 0, 16, 10),
                      child: Text(t('${t.number(list.length)} ${list.length == 1 ? 'Platz' : 'Plätze'}', '${t.number(list.length)} ${list.length == 1 ? 'site' : 'sites'}'), style: mutedText),
                    ),
                ],
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 28),
              sliver: SliverList.builder(itemCount: _ready ? list.length : 0, itemBuilder: (_, i) => CampCard(list[i], data: _data, showDistance: spot != null)),
            ),
          ],
        );
      },
    );
  }
}
