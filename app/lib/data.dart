/// Everything the app shows, and where it comes from.
///
/// Events, places and camp sites are files on the project's website, one per degree of
/// latitude and longitude. So the server only learns the rough area, never the position.
/// What was loaded once stays on the phone and also works without internet.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import 'days.dart';
import 'kinds.dart';
import 'spots.dart';
import 'weather.dart';

const repoUrl = 'https://github.com/KungFuBrot/ActivityFinder';
const appSite = 'https://kungfubrot.github.io/ActivityFinder/';
const streamingSite = 'https://kungfubrot.github.io/Streaming/';

/// Another address for trying things out: `--dart-define=DATA_URL=http://localhost:5219/data`
const dataUrl = String.fromEnvironment('DATA_URL', defaultValue: 'https://kungfubrot.github.io/ActivityFinder/data');

typedef Json = Map<String, dynamic>;

/// Something with a position on the map.
abstract class Located {
  String get name;
  double get lat;
  double get lon;
}

class Event implements Located {
  Event.fromJson(Json j)
    : name = j['n'] as String,
      kind = Kind.of(j['k'] as String?),
      lat = (j['y'] as num).toDouble(),
      lon = (j['x'] as num).toDouble(),
      approximate = j['a'] == 1,
      venue = j['l'] as String? ?? '',
      town = j['c'] as String? ?? '',
      source = j['s'] as String,
      credit = j['q'] as String? ?? '',
      url = j['u'] as String?,
      text = j['b'] as String? ?? '',
      family = j['f'] == 1,
      free = j['g'] == 1,
      dates = (j['d'] as List?)?.cast<String>() ?? const [],
      span = switch (j['r']) {
        [final String from, final String to] => (from, to),
        _ => null,
      };

  @override
  final String name;
  @override
  final double lat, lon;
  final Kind kind;

  /// The position is only the middle of the town.
  final bool approximate;
  final String venue, town, source, credit, text;
  final String? url;
  final bool family, free;

  /// Single dates in order, with the time if it is known.
  final List<String> dates;

  /// First and last day of something that is on all the time, like an exhibition.
  final (String, String)? span;

  /// The next date in a period, or null. What began more than two hours ago is over.
  String? next(String first, String last, DateTime now) {
    final over = stampOf(now.subtract(const Duration(hours: 2)));
    for (final date in dates) {
      final day = date.substring(0, 10);
      if (day.compareTo(first) >= 0 && day.compareTo(last) <= 0 && (date.length == 10 || date.compareTo(over) >= 0)) return date;
    }
    return null;
  }

  bool runsIn(String first, String last) => span != null && span!.$1.compareTo(last) <= 0 && span!.$2.compareTo(first) >= 0;

  late final String searchText = plain('$name $venue $town ${kind.de} ${kind.en}');
}

class Place implements Located {
  Place.fromJson(Json j)
    : name = j['n'] as String,
      kind = PlaceKind.values.byName(j['k'] as String),
      lat = (j['y'] as num).toDouble(),
      lon = (j['x'] as num).toDouble(),
      town = j['c'] as String? ?? '',
      url = j['u'] as String?,
      hours = j['h'] as String? ?? '',
      indoors = j['i'] == 1,
      wheelchair = j['w'] == 1,
      free = j['g'] == 1;

  @override
  final String name;
  @override
  final double lat, lon;
  final PlaceKind kind;
  final String town, hours;
  final String? url;
  final bool indoors, wheelchair, free;

  late final String searchText = plain('$name $town ${kind.de} ${kind.en}');
}

class Camp implements Located {
  Camp.fromJson(Json j)
    : name = j['n'] as String,
      pitch = j['k'] == 'van',
      lat = (j['y'] as num).toDouble(),
      lon = (j['x'] as num).toDouble(),
      town = j['c'] as String? ?? '',
      country = j['cc'] as String? ?? 'DE',
      street = j['st'] as String? ?? '',
      url = j['u'] as String?,
      phone = j['tel'] as String? ?? '',
      hours = j['h'] as String? ?? '',
      equipment = {
        for (final e in Equipment.values)
          if ((j['o'] as String? ?? '').contains(e.letter)) e,
      },
      charge = j['p'] as String? ?? '',
      free = j['g'] == 1,
      capacity = j['cap'] as int?,
      stars = j['str'] as int?,
      simple = j['nc'] == 1,
      complete = true;

  /// A row of the list of names: [name, pitch, latitude, longitude, town, country, equipment, free, stars, simple]
  Camp.fromRow(List<dynamic> r)
    : name = r[0] as String,
      pitch = r[1] == 1,
      lat = (r[2] as num).toDouble(),
      lon = (r[3] as num).toDouble(),
      town = r[4] as String,
      country = r[5] as String,
      equipment = {
        for (final e in Equipment.values)
          if ((r[6] as String).contains(e.letter)) e,
      },
      free = r[7] == 1,
      stars = r[8] == 0 ? null : r[8] as int,
      simple = r[9] == 1,
      street = '',
      phone = '',
      hours = '',
      charge = '',
      url = null,
      capacity = null,
      complete = false;

  @override
  final String name;
  @override
  final double lat, lon;

  /// A pitch for motorhomes, not a camp site.
  final bool pitch;
  final String town, country, street, phone, hours, charge;
  final String? url;
  final Set<Equipment> equipment;
  final bool free, simple;
  final int? capacity, stars;

  /// Whether address, phone and the like are known; see [AppData.wholeCamp].
  final bool complete;

  late final String searchText = plain('$name $town');
}

/// Something and how far away it is.
class Near<T extends Located> {
  const Near(this.item, this.km);
  final T item;
  final double km;
}

class Source {
  Source.fromJson(Json j) : name = j['name'] as String, url = j['url'] as String, licence = j['licence'] as String, day = j['day'] as String? ?? '', count = j['count'] as int;
  final String name, url, licence, day;
  final int count;
}

class Index {
  Index.fromJson(Json j)
    : date = j['generated_at'] as String,
      events = {...((j['tiles'] as Json)['events'] as List).cast<String>()},
      places = {...((j['tiles'] as Json)['places'] as List).cast<String>()},
      camping = {...((j['tiles'] as Json)['camping'] as List).cast<String>()},
      sources = {for (final MapEntry(:key, :value) in (j['sources'] as Json).entries) key: Source.fromJson(value as Json)};

  final String date;

  /// Names of the files that exist.
  final Set<String> events, places, camping;
  final Map<String, Source> sources;
}

// ---------------------------------------------------------------- streaming

/// A film or a series.
class Film {
  Film.fromJson(Json j)
    : name = j['title'] as String,
      year = j['year'] as int?,
      poster = j['poster'] as String?,
      rating = (j['rating'] as num?)?.toDouble(),
      overview = j['overview'] as String? ?? '',
      url = j['url'] as String?;

  final String name, overview;
  final int? year;
  final String? poster, url;
  final double? rating;

  String image(String size) => 'https://image.tmdb.org/t/p/$size$poster';
}

/// A streaming service or a hand-picked list across all of them.
class Chart {
  Chart.fromJson(Json j, {required this.collection})
    : id = j['id'] as String,
      name = j['name'] as String,
      logo = j['logo'] as String?,
      description = j['description'] as String? ?? '',
      movies = (j['movies'] as List).cast<String>(),
      series = (j['series'] as List).cast<String>(),
      available = {for (final MapEntry(:key, :value) in ((j['available'] as Json?) ?? const {}).entries) key: (value as List).cast<String>()};

  final String id, name, description;
  final String? logo;
  final bool collection;
  final List<String> movies, series;
  final Map<String, List<String>> available;
}

class Streaming {
  Streaming.fromJson(Json j)
    : date = j['generated'] as String,
      titles = {for (final MapEntry(:key, :value) in (j['titles'] as Json).entries) key: Film.fromJson(value as Json)},
      charts = [
        for (final c in (j['collections'] as List?) ?? const []) Chart.fromJson(c as Json, collection: true),
        for (final s in j['services'] as List) Chart.fromJson(s as Json, collection: false),
      ];

  final String date;
  final Map<String, Film> titles;
  final List<Chart> charts;

  Chart? chart(String id) => charts.where((c) => c.id == id).firstOrNull;
  String serviceName(String id) => chart(id)?.name ?? id;
}

// ---------------------------------------------------------------- loading

class _Kept {
  _Kept(this.value, this.time);
  final Object value;
  final DateTime time;
}

class AppData extends ChangeNotifier {
  AppData({http.Client? client, this.folder, DateTime Function()? clock, this.onTheSide = compute}) : _client = client ?? http.Client(), now = clock ?? DateTime.now;

  final http.Client _client;

  /// Where files are kept; null on the website, where the browser keeps them for a while.
  final Directory? folder;
  final DateTime Function() now;

  /// Runs heavy work without the screen standing still. Tests do it directly.
  final Future<R> Function<M, R>(ComputeCallback<M, R> work, M input) onTheSide;

  final _kept = <String, _Kept>{};
  final _running = <String, Future<bool>>{};

  /// Whether the last attempt to reach the internet failed.
  bool offline = false;

  static const _eventsFresh = Duration(hours: 6), _placesFresh = Duration(days: 7);

  T? _value<T>(String name) => _kept[name]?.value as T?;

  Index? get index => _value('index');
  Streaming? get streaming => _value('streaming');
  Weather? weatherAt(Spot spot) => _value(_weatherName(spot));

  static String _weatherName(Spot s) => 'weather_${s.lat.toStringAsFixed(1)}_${s.lon.toStringAsFixed(1)}';

  Future<bool> loadIndex() => _load('index', Uri.parse('$dataUrl/index.json'), _eventsFresh, Index.fromJson);
  Future<bool> loadStreaming() => _load('streaming', Uri.parse('${streamingSite}data.json'), _eventsFresh, Streaming.fromJson);

  // ---------------------------------------------------------------- camping

  /// Degrees per file; CAMPING_TILE in scripts/update.py.
  static const _campTile = 2;

  /// Loads the camp sites around a spot, anywhere in Europe.
  Future<bool> loadCamps(Spot spot, int radius) async {
    final fine = await loadIndex();
    final done = await Future.wait([for (final tile in _campTiles(spot, radius) ?? const <String>{}) _loadCampTile(tile)]);
    return fine && !done.contains(false);
  }

  Future<bool> _loadCampTile(String tile) =>
      _load('camping_$tile', Uri.parse('$dataUrl/camping/$tile.json'), _placesFresh, (j) => [for (final c in j['items'] as List) Camp.fromJson(c as Json)]);

  Set<String>? _campTiles(Spot spot, int radius) => index == null ? null : spot.tiles(radius.toDouble(), size: _campTile).intersection(index!.camping);

  bool campsReady(Spot spot, int radius) => _campTiles(spot, radius)?.every((t) => _kept.containsKey('camping_$t')) ?? false;

  List<Near<Camp>> campsNear(Spot spot, int radius) => within([for (final tile in _campTiles(spot, radius) ?? const <String>{}) ...?_value<List<Camp>>('camping_$tile')], spot, radius);

  /// The names of all camp sites in Europe, only loaded when somebody searches by name.
  List<Camp>? get campNames => _value('names');
  Future<bool> loadCampNames() => _load('names', Uri.parse('$dataUrl/camping_names.json'), _placesFresh, null, heavy: _campRows);

  static List<Camp> _campRows(String text) => [for (final row in (jsonDecode(text) as Json)['items'] as List) Camp.fromRow(row as List)..searchText];

  /// A camp site found by name with everything that is known about it. Without internet it stays as it is.
  Future<Camp> wholeCamp(Camp camp) async {
    if (camp.complete) return camp;
    final tile = Spot('', camp.lat, camp.lon).tiles(0, size: _campTile).first;
    await _loadCampTile(tile);
    return (_value<List<Camp>>('camping_$tile') ?? const []).where((c) => c.name == camp.name && (c.lat - camp.lat).abs() < 0.0002 && (c.lon - camp.lon).abs() < 0.0002).firstOrNull ?? camp;
  }

  // ---------------------------------------------------------------- around a place

  /// Weather of the German weather service through Bright Sky. The position is rounded to about ten kilometres.
  Future<bool> loadWeather(Spot spot) {
    final today = dayOf(now());
    final url = Uri.https('api.brightsky.dev', '/weather', {
      'lat': spot.lat.toStringAsFixed(1), 'lon': spot.lon.toStringAsFixed(1), 'date': today, 'last_date': plusDays(today, 2), 'tz': 'Europe/Berlin', //
    });
    return _load(_weatherName(spot), url, const Duration(hours: 1), Weather.fromJson);
  }

  /// Loads events and places around a spot. Returns false if something is missing.
  Future<bool> loadAround(Spot spot, int radius) async {
    var fine = await loadIndex();
    final index = this.index;
    if (index == null) return false;
    final tiles = spot.tiles(radius.toDouble());
    final done = await Future.wait([
      for (final tile in tiles.intersection(index.events))
        _load('events_$tile', Uri.parse('$dataUrl/events/$tile.json'), _eventsFresh, (j) => [for (final e in j['items'] as List) Event.fromJson(e as Json)]),
      for (final tile in tiles.intersection(index.places)) _load('places_$tile', Uri.parse('$dataUrl/places/$tile.json'), _placesFresh, _places),
    ]);
    return fine && !done.contains(false);
  }

  static List<Place> _places(Json j) => [
    for (final p in (j['items'] as List).cast<Json>())
      if (PlaceKind.values.asNameMap().containsKey(p['k'])) Place.fromJson(p), // newer data may know more kinds
  ];

  /// Whether everything for this area is there, so that an empty list means "nothing on".
  bool isReady(Spot spot, int radius) {
    final index = this.index;
    if (index == null) return false;
    final tiles = spot.tiles(radius.toDouble());
    return tiles.intersection(index.events).every((t) => _kept.containsKey('events_$t')) && tiles.intersection(index.places).every((t) => _kept.containsKey('places_$t'));
  }

  List<Near<Event>> eventsNear(Spot spot, int radius) => _near<Event>('events', spot, radius);
  List<Near<Place>> placesNear(Spot spot, int radius) => _near<Place>('places', spot, radius);

  /// Nearest first.
  List<Near<T>> _near<T extends Located>(String kind, Spot spot, int radius) => within([
    for (final tile in spot.tiles(radius.toDouble())) ...?_value<List<T>>('${kind}_$tile'),
  ], spot, radius);

  static List<Near<T>> within<T extends Located>(Iterable<T> items, Spot spot, int radius) => [
    for (final item in items)
      if (spot.distanceTo(item.lat, item.lon) case final km when km <= radius) Near(item, km),
  ]..sort((a, b) => a.km.compareTo(b.km));

  /// Loads everything again that was asked for so far.
  Future<bool> refresh(Spot? spot, int radius) async {
    for (final MapEntry(:key, :value) in _kept.entries.toList()) {
      _kept[key] = _Kept(value.value, DateTime.fromMillisecondsSinceEpoch(0));
    }
    final done = await Future.wait([loadIndex(), loadStreaming(), if (campNames != null) loadCampNames(), if (spot != null) ...[loadAround(spot, radius), loadWeather(spot)]]);
    return !done.contains(false);
  }

  /// One file: from memory while it is fresh, else from the phone and then from the internet.
  /// Returns whether there is a usable state.
  Future<bool> _load(String name, Uri url, Duration fresh, Object Function(Json)? parse, {Object Function(String)? heavy}) {
    final kept = _kept[name];
    if (kept != null && now().difference(kept.time) < fresh) return Future.value(true);
    Future<Object> read(String text) async => heavy != null ? await onTheSide(heavy, text) : parse!(jsonDecode(text) as Json);
    return _running[name] ??= _fetch(name, url, fresh, read).whenComplete(() {
      _running.remove(name); // in braces: returning this future would make it wait for itself
    });
  }

  Future<bool> _fetch(String name, Uri url, Duration fresh, Future<Object> Function(String) read) async {
    final file = folder == null ? null : File('${folder!.path}/$name.json');
    if (!_kept.containsKey(name) && file != null) {
      try {
        if (file.existsSync()) {
          final time = file.lastModifiedSync();
          _kept[name] = _Kept(await read(await file.readAsString()), time);
          notifyListeners();
          if (now().difference(time) < fresh) return true;
        }
      } on Object catch (e) {
        debugPrint('saved $name: $e'); // damaged: load it again
      }
    }
    try {
      final answer = await _client.get(url).timeout(const Duration(seconds: 25));
      if (answer.statusCode != 200) throw HttpException('${answer.statusCode}', uri: url);
      final text = utf8.decode(answer.bodyBytes);
      _kept[name] = _Kept(await read(text), now());
      offline = false;
      if (file != null) await file.writeAsString(text, flush: true);
      return true;
    } on Object catch (e) {
      debugPrint('$name: $e');
      offline = true;
      return _kept.containsKey(name);
    } finally {
      notifyListeners();
    }
  }

  /// Removes files of areas and days that are no longer needed.
  Future<void> tidy() async {
    try {
      await for (final entry in folder?.list() ?? const Stream<FileSystemEntity>.empty()) {
        if (entry is File && RegExp(r'(events|places|camping|weather)_[^/\\]*\.json$').hasMatch(entry.path) && now().difference(entry.lastModifiedSync()).inDays > 30) await entry.delete();
      }
    } on FileSystemException catch (e) {
      debugPrint('tidy: $e');
    }
  }
}
