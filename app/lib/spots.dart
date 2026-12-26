/// Places to search around: the list of all German towns that comes with the app, and the phone's position.
library;

import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';

import 'texts.dart';

class Spot {
  const Spot(this.name, this.lat, this.lon, {this.state = '', this.wide = false});
  Spot.fromJson(Map<String, dynamic> j) : this(j['name'] as String, (j['lat'] as num).toDouble(), (j['lon'] as num).toDouble(), state: j['state'] as String? ?? '');

  final String name, state;
  final double lat, lon;

  /// A whole region such as Tuscany, where a small radius around the middle makes no sense.
  final bool wide;

  Map<String, dynamic> toJson() => {'name': name, 'lat': lat, 'lon': lon, 'state': state};

  /// Exact enough up to a few hundred kilometres.
  double distanceTo(double lat2, double lon2) {
    final x = (lon2 - lon) * cos((lat + lat2) / 2 * pi / 180);
    return 111.2 * sqrt(pow(lat2 - lat, 2) + x * x);
  }

  /// Names of the data files that a circle around the spot touches. "48_11" begins at 48 degrees north
  /// and 11 degrees east and is [size] degrees wide and high.
  Set<String> tiles(double km, {int size = 1}) {
    final dy = km / 111.2, dx = dy / cos(lat * pi / 180);
    int corner(double degrees) => (degrees / size).floor() * size;
    return {
      for (var y = corner(lat - dy); y <= corner(lat + dy); y += size)
        for (var x = corner(lon - dx); x <= corner(lon + dx); x += size) '${y}_$x',
    };
  }
}

class Town {
  Town(this.name, this.codes, this.state, this.lat, this.lon, {this.local = '', this.country = 'DE', this.region = false}) : key = plain(name), localKey = local.isEmpty ? '' : plain(local);

  /// Name, postal codes (only in Germany) and German state.
  final String name, codes, state;

  /// The name on the spot if it differs: Venezia for Venedig.
  final String local;
  final String country, key, localKey;
  final double lat, lon;

  /// An island, a lake or a region, not a town.
  final bool region;

  Spot get spot => Spot(name, lat, lon, state: state, wide: region);
}

const _folded = {
  'ä': 'a', 'ö': 'o', 'ü': 'u', 'ß': 'ss', 'à': 'a', 'á': 'a', 'â': 'a', 'ã': 'a', 'å': 'a', 'ā': 'a', 'ă': 'a', 'ą': 'a', 'æ': 'ae', 'ç': 'c', 'ć': 'c', 'č': 'c', //
  'ď': 'd', 'đ': 'd', 'ð': 'd', 'è': 'e', 'é': 'e', 'ê': 'e', 'ë': 'e', 'ē': 'e', 'ė': 'e', 'ę': 'e', 'ě': 'e', 'ğ': 'g', 'ģ': 'g', 'ì': 'i', 'í': 'i', 'î': 'i', 'ï': 'i', //
  'ī': 'i', 'į': 'i', 'ı': 'i', 'ķ': 'k', 'ł': 'l', 'ļ': 'l', 'ľ': 'l', 'ñ': 'n', 'ń': 'n', 'ņ': 'n', 'ň': 'n', 'ò': 'o', 'ó': 'o', 'ô': 'o', 'õ': 'o', 'ø': 'o', 'ő': 'o', //
  'œ': 'oe', 'ŕ': 'r', 'ř': 'r', 'ś': 's', 'š': 's', 'ş': 's', 'ș': 's', 'ť': 't', 'ţ': 't', 'ț': 't', 'þ': 'th', 'ù': 'u', 'ú': 'u', 'û': 'u', 'ū': 'u', 'ů': 'u', 'ű': 'u', //
  'ų': 'u', 'ý': 'y', 'ÿ': 'y', 'ź': 'z', 'ż': 'z', 'ž': 'z',
};
final _special = RegExp('[^a-z0-9 ]');
final _gap = RegExp('[^a-z0-9]+');

/// Small letters without accents, so that "munchen" and "Muenchen" both find München, and "porec" finds Poreč.
/// Other alphabets stay as they are.
String plain(String text) {
  final low = text.toLowerCase();
  final latin = _special.hasMatch(low) ? low.replaceAllMapped(_special, (m) => _folded[m[0]] ?? m[0]!) : low;
  final result = latin.replaceAll(_gap, ' ').trim();
  return result.isEmpty ? low.trim() : result;
}

String _loose(String key) => key.replaceAll('ae', 'a').replaceAll('oe', 'o').replaceAll('ue', 'u');

class Towns {
  Towns(this.all);

  /// Large towns first.
  final List<Town> all;

  static Future<Towns> load() async => _german(await rootBundle.loadString('assets/places.json'));

  /// All of Europe, for the camping page. Large, so it is read on the side and only when needed.
  static Future<Towns> loadEurope(Towns germany) async => Towns([...await compute(_european, await rootBundle.loadString('assets/europe.json')), ...germany.all]);

  static Towns _german(String text) => Towns([
    for (final row in ((jsonDecode(text) as Map<String, dynamic>)['places'] as List).cast<List<dynamic>>())
      Town(row[0] as String, row[1] as String, row[2] as String, (row[3] as num).toDouble(), (row[4] as num).toDouble()),
  ]);

  static List<Town> _european(String text) => [
    for (final row in ((jsonDecode(text) as Map<String, dynamic>)['places'] as List).cast<List<dynamic>>())
      Town(row[0] as String, '', '', (row[3] as num).toDouble(), (row[4] as num).toDouble(), local: row[1] as String, country: row[2] as String, region: row[5] != 't'),
  ];

  /// Towns for a name or postal code: exact names first, then beginnings, then parts of a name.
  List<Town> search(String text, {int limit = 8}) {
    final wanted = plain(text);
    if (wanted.length < 2) return const [];
    // "23568", also "23568 Lübeck" and "D-23568"
    final match = RegExp(r'^(\d{2,5})$|^(?:d )?(\d{5})\b').firstMatch(wanted), code = match?[1] ?? match?[2];
    if (code != null) {
      final found = _withCode(code, limit);
      // Post office boxes and companies have codes of their own; the codes around them begin with the same digits.
      for (var n = 4; code.length == 5 && found.isEmpty && n > 1; n--) {
        found.addAll(_withCode(code.substring(0, n), limit));
      }
      return found;
    }
    final other = _loose(wanted);
    final exact = <Town>[], begins = <Town>[], contains = <Town>[];
    for (final t in all) {
      final loose = _loose(t.key);
      if (t.key == wanted || loose == other || t.localKey == wanted) {
        exact.add(t);
      } else if (t.key.startsWith(wanted) || loose.startsWith(other) || t.localKey.startsWith(wanted)) {
        begins.add(t);
      } else if (contains.length < limit && t.key.contains(' $wanted')) {
        contains.add(t);
      }
    }
    // The lists for Europe and for Germany overlap.
    final result = <Town>[];
    for (final t in [...exact, ...begins, ...contains]) {
      if (result.length == limit) break;
      if (!result.any((r) => r.name == t.name && r.country == t.country && r.spot.distanceTo(t.lat, t.lon) < 15)) result.add(t);
    }
    return result;
  }

  List<Town> _withCode(String code, int limit) => all.where((t) => t.codes.isNotEmpty && t.codes.split(' ').any((c) => c.startsWith(code))).take(limit).toList();

  Town nearest(double lat, double lon) {
    final here = Spot('', lat, lon);
    var best = all.first, km = double.infinity;
    for (final t in all) {
      final d = t.region ? double.infinity : here.distanceTo(t.lat, t.lon);
      if (d < km) (best, km) = (t, d);
    }
    return best;
  }
}

/// Asks the phone where it is. Replaced in tests.
typedef Locate = Future<({double lat, double lon})> Function(Texts t);

/// Says in the user's words why there is no position.
class NoPosition implements Exception {
  const NoPosition(this.message);
  final String message;
}

/// One rough position, only when asked for. The app never follows the phone.
Future<({double lat, double lon})> locatePhone(Texts t) async {
  if (!await Geolocator.isLocationServiceEnabled()) {
    throw NoPosition(t('Der Standort ist auf dem Gerät ausgeschaltet.', 'Location is switched off on the device.'));
  }
  var permission = await Geolocator.checkPermission();
  if (permission == LocationPermission.denied) permission = await Geolocator.requestPermission();
  if (permission == LocationPermission.deniedForever || permission == LocationPermission.denied) {
    throw NoPosition(t('Die App darf den Standort nicht nutzen. Gib einfach deinen Ort ein.', 'The app may not use the location. Just enter your town.'));
  }
  try {
    final p = await Geolocator.getCurrentPosition(locationSettings: const LocationSettings(accuracy: LocationAccuracy.low, timeLimit: Duration(seconds: 15)));
    return (lat: p.latitude, lon: p.longitude);
  } on Object {
    final last = kIsWeb ? null : await Geolocator.getLastKnownPosition(); // browsers do not remember one
    if (last == null) throw NoPosition(t('Der Standort ist gerade nicht zu finden. Gib einfach deinen Ort ein.', 'The position cannot be found right now. Just enter your town.'));
    return (lat: last.latitude, lon: last.longitude);
  }
}
