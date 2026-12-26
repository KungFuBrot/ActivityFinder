import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:activityfinder/data.dart';
import 'package:activityfinder/days.dart';
import 'package:activityfinder/events_page.dart';
import 'package:activityfinder/ideas.dart';
import 'package:activityfinder/kinds.dart';
import 'package:activityfinder/settings_page.dart';
import 'package:activityfinder/spots.dart';
import 'package:activityfinder/texts.dart';
import 'package:activityfinder/weather.dart';

Event event(String name, {List<String>? d, List<String>? r, String k = 'musik'}) => Event.fromJson({'n': name, 'k': k, 'y': 49.0, 'x': 12.1, 's': 'by', 'd': ?d, 'r': ?r});

Weather weather(String day, {double degrees = 15, double rain = 0, String icon = 'cloudy'}) => Weather.fromJson({
  'weather': [
    for (var h = 0; h < 24; h++) {'timestamp': '${day}T${h.toString().padLeft(2, '0')}:00:00+01:00', 'temperature': degrees, 'precipitation': rain, 'icon': icon},
  ],
});

void main() {
  const de = Texts(Lang.de), en = Texts(Lang.en);
  TestWidgetsFlutterBinding.ensureInitialized();

  group('days', () {
    test('plusDays goes over months, years and the change of the clocks', () {
      expect(plusDays('2026-12-31', 1), '2027-01-01');
      expect(plusDays('2026-03-28', 2), '2026-03-30');
      expect(plusDays('2026-10-24', 2), '2026-10-26');
    });

    test('weekend', () {
      expect(periodOf(When.weekend, DateTime(2026, 12, 23, 12)), ('2026-12-26', '2026-12-27')); // Wednesday
      expect(periodOf(When.weekend, DateTime(2026, 12, 26, 12)), ('2026-12-26', '2026-12-27')); // Saturday
      expect(periodOf(When.weekend, DateTime(2026, 12, 27, 12)), ('2026-12-27', '2026-12-27')); // Sunday
      expect(periodOf(When.weekend, DateTime(2026, 12, 28, 12)), ('2027-01-02', '2027-01-03')); // Monday
    });
  });

  group('events', () {
    final now = DateTime(2026, 12, 26, 20, 30);

    test('what began more than two hours ago is over', () {
      expect(event('a', d: ['2026-12-26T18:00']).next('2026-12-26', '2026-12-26', now), null);
      expect(event('a', d: ['2026-12-26T19:00']).next('2026-12-26', '2026-12-26', now), '2026-12-26T19:00');
      expect(event('a', d: ['2026-12-26']).next('2026-12-26', '2026-12-26', now), '2026-12-26');
      expect(event('a', d: ['2026-12-26T18:00', '2026-12-28T18:00']).next('2026-12-26', '2027-01-01', now), '2026-12-28T18:00');
    });

    test('a programme is in order, by day and then by distance', () {
      final p = Programme([
        Near(event('later', d: ['2026-12-28T10:00']), 1),
        Near(event('far', d: ['2026-12-27T10:00']), 9),
        Near(event('near', d: ['2026-12-27T19:00']), 2),
        Near(event('show', r: ['2026-01-01', '2026-12-30']), 2),
        Near(event('over', r: ['2026-01-01', '2026-12-25']), 2),
      ], When.week, now);
      expect([for (final (_, e) in p.dated) e.item.name], ['near', 'far', 'later']);
      expect([for (final e in p.running) e.item.name], ['show']);
    });

    test('search ignores umlauts and the order of words', () {
      final events = [Near(event('Frühstück im Schloß', d: ['2026-12-27']), 1)];
      expect(Programme(events, When.all, now, search: 'schloss fruh').length, 1);
      expect(Programme(events, When.all, now, search: 'Turm').length, 0);
    });
  });

  group('places', () {
    const munich = Spot('München', 48.14, 11.58);

    test('distance', () {
      expect(munich.distanceTo(52.52, 13.405), closeTo(504, 5)); // Berlin
      expect(munich.distanceTo(48.14, 11.58), 0);
    });

    test('tiles cover the whole circle', () {
      expect(munich.tiles(10), {'48_11'});
      expect(munich.tiles(50), {'47_10', '47_11', '47_12', '48_10', '48_11', '48_12'});
    });

    test('search by name, spelling and postal code', () async {
      final towns = await Towns.load();
      expect(towns.all.length, greaterThan(12000));
      for (final text in ['München', 'munchen', 'Muenchen', '80331']) {
        expect(towns.search(text).first.name, 'München', reason: text);
      }
      expect(towns.search('Berlin').first.name, 'Berlin');
      expect(towns.search('Regensb').first.name, 'Regensburg');
      expect(towns.search('x'), isEmpty);
      expect(towns.nearest(49.015, 12.1).name, 'Regensburg');
    });

    test('every postal code finds its town', () async {
      final towns = await Towns.load();
      for (final (text, name) in [
        // GeoNames gives no accuracy for these, as for companies.
        ('23566', 'Lübeck'), ('23568', 'Lübeck'), ('23569', 'Lübeck'), ('68305', 'Mannheim'), ('14467', 'Potsdam'), ('24159', 'Kiel'), ('39120', 'Magdeburg'), ('65207', 'Wiesbaden'), ('64646', 'Heppenheim (Bergstraße)'), //
        // GeoNames does not have these at all.
        ('04861', 'Torgau'), ('99090', 'Erfurt'), ('64760', 'Oberzent'), ('33333', 'Gütersloh'), //
        // The main town comes before the villages with the same code.
        ('17291', 'Prenzlau'), ('16845', 'Neustadt (Dosse)'), //
        // Written with the town, and the code of post office boxes.
        ('23568 Lübeck', 'Lübeck'), ('D-23568', 'Lübeck'), ('23501', 'Lübeck'), //
        ('Heppenheim', 'Heppenheim (Bergstraße)'), ('Roßlau', 'Roßlau'),
      ]) {
        expect(towns.search(text).firstOrNull?.name, name, reason: text);
      }
      expect({for (final t in towns.all) ...t.codes.split(' ')}.length, greaterThan(8300));
      expect(towns.all.where((t) => RegExp('GmbH|Sparkasse|Amtsgericht').hasMatch(t.name)), isEmpty);
    });
  });

  group('Europe', () {
    test('search with German, local and unaccented names', () async {
      final germany = await Towns.load(), europe = await Towns.loadEurope(germany);
      expect(europe.all.length, greaterThan(60000));
      for (final (text, name, country) in [
        ('Venedig', 'Venedig', 'IT'), ('venezia', 'Venedig', 'IT'), ('Rom', 'Rom', 'IT'), ('porec', 'Poreč', 'HR'), ('Gardasee', 'Gardasee', 'IT'), ('lago di garda', 'Gardasee', 'IT'), //
        ('Malaga', 'Málaga', 'ES'), ('kobenhavn', 'Kopenhagen', 'DK'), ('Rügen', 'Rügen', 'DE'), ('Korsika', 'Korsika', 'FR'), ('Paris', 'Paris', 'FR'), ('93047', 'Regensburg', 'DE'), //
      ]) {
        final found = europe.search(text).first;
        expect((found.name, found.country), (name, country), reason: text);
      }
      expect(europe.search('23 August').first.country, 'RO', reason: 'a name, not a postal code');
      expect(europe.search('Gardasee').first.spot.wide, true);
      expect(europe.search('Regensburg').where((t) => t.name == 'Regensburg').length, 1);
      expect(europe.nearest(45.44, 12.33).name, 'Venedig');
      for (final t in europe.all) {
        if (!countries.containsKey(t.country)) fail('no name for ${t.country}');
      }
    });

    test('files of two degrees, also west of Greenwich', () {
      expect(const Spot('', 45.6, 10.7).tiles(50, size: 2), {'44_10', '46_10'});
      expect(const Spot('', 38.7, -9.1).tiles(10, size: 2), {'38_-10'});
      expect(const Spot('', 51.5, -0.1).tiles(20, size: 2), {'50_-2', '50_0'});
    });

    test('the scripts collect the same countries', () {
      final list = RegExp(r'COUNTRIES = \(\s*"([A-Z ]+)"').firstMatch(File('../scripts/common.py').readAsStringSync())![1]!.split(' ');
      expect(list.toSet(), countries.keys.toSet());
      expect(File('../scripts/update.py').readAsStringSync(), contains('CAMPING_TILE = 2 '));
    });
  });

  group('weather', () {
    final noon = DateTime(2026, 6, 10, 12);

    test('sums up the rest of the day', () {
      final dry = weather('2026-06-10', degrees: 24.6, icon: 'clear-day').today(noon)!;
      expect((dry.sky, dry.high, dry.wet), (Sky.sunny, 25, false));
      expect(weather('2026-06-10', rain: 0.8, icon: 'rain').today(noon)!.sky, Sky.rain);
      expect(weather('2026-06-09').today(noon), null);
    });

    test('late in the evening there is still something to say', () {
      expect(weather('2026-06-10').today(DateTime(2026, 6, 10, 23, 40)), isNotNull);
    });
  });

  group('ideas', () {
    const dry = Outlook(Sky.sunny, 15, 24, 0), wet = Outlook(Sky.rain, 8, 12, 6), snow = Outlook(Sky.snow, -4, -1, 3);
    final summer = DateTime(2026, 7, 10, 11), winter = DateTime(2026, 1, 10, 11);

    test('there are enough for every day, company and weather', () {
      for (var month = 1; month <= 12; month++) {
        for (final hour in [9, 15, 21]) {
          for (final company in Company.values) {
            for (final outlook in [dry, wet, snow, null]) {
              final found = ideasFor(now: DateTime(2026, month, 12, hour), weather: outlook, company: company);
              expect(found.length, greaterThanOrEqualTo(8), reason: '$month $hour $company ${outlook?.sky}');
              expect(found.toSet().length, found.length);
            }
          }
        }
      }
    });

    test('rain keeps people under a roof, except for rain ideas', () {
      final found = ideasFor(now: summer, weather: wet, company: Company.all);
      expect(found.where((i) => i.setting == Setting.outside && !i.rain), isEmpty);
      expect(found.first.setting != Setting.home, true);
      expect(found.where((i) => i.rain), isNotEmpty);
      expect(ideasFor(now: summer, weather: dry, company: Company.all).where((i) => i.rain || i.snow), isEmpty);
    });

    test('snow ideas only with snow, bathing only when it is warm', () {
      bool any(List<Idea> list, String name) => list.any((i) => i.en == name);
      expect(any(ideasFor(now: winter, weather: snow, company: Company.all), 'Get the sledge'), true);
      expect(any(ideasFor(now: winter, weather: dry, company: Company.all), 'Get the sledge'), false);
      expect(any(ideasFor(now: summer, weather: dry, company: Company.all), 'Into the water'), true);
      expect(any(ideasFor(now: winter, weather: const Outlook(Sky.sunny, 0, 6, 0), company: Company.all), 'Into the water'), false);
    });

    test('children do not get ideas for others', () {
      final found = ideasFor(now: summer, weather: dry, company: Company.kids);
      expect(found.where((i) => i.only != null && i.only != Company.kids || i.not.contains(Company.kids)), isEmpty);
    });

    test('the same all day, another order after shuffling', () {
      List<String> names(int hour, int round) => [for (final i in ideasFor(now: DateTime(2026, 7, 10, hour), weather: dry, company: Company.all, round: round)) i.en];
      expect(names(10, 0), names(12, 0));
      expect(names(10, 0), isNot(names(10, 1)));
    });
  });

  group('texts', () {
    test('distances and dates', () {
      expect([de.distance(0.42), de.distance(3.26), de.distance(42.4)], ['500\u00a0m', '3,3\u00a0km', '42\u00a0km']);
      expect(de.dayTitle('2026-12-26', '2026-12-26'), 'Heute, Samstag');
      expect(en.dayTitle('2026-12-27', '2026-12-26'), 'Tomorrow, Sunday');
      expect(de.dayTitle('2026-12-29', '2026-12-26'), 'Dienstag, 29. Dezember');
      expect(de.time('2026-12-29T19:30'), '19:30\u00a0Uhr');
      expect(de.time('2026-12-29'), '');
      expect(de.number(7271), '7.271');
    });

    test('opening hours', () {
      expect(de.hours('Tu-Su 10:00-17:00; PH off'), 'Di–So 10:00–17:00\nFeiertage geschlossen');
      expect(de.hours('24/7'), 'Immer geöffnet');
      expect(en.hours('Mo-Fr 10:00-18:00'), 'Mo–Fr 10:00–18:00');
    });
  });

  test('the version is the same everywhere', () {
    expect(File('pubspec.yaml').readAsStringSync(), contains('version: $appVersion+'));
    expect(File('../README.md').readAsStringSync(), contains('[ActivityFinder-$appVersion.apk](https://github.com/KungFuBrot/ActivityFinder/releases/download/v$appVersion/ActivityFinder-$appVersion.apk)'));
  });

  test('kinds match the scripts', () {
    final scripts = File('../scripts/events.py').readAsStringSync(), places = File('../scripts/places.py').readAsStringSync();
    final keys = RegExp(r'CATEGORIES = \((.*)\)').firstMatch(scripts)![1]!;
    expect(RegExp(r'"(\w+)"').allMatches(keys).map((m) => m[1]).toSet(), {for (final k in Kind.values) k.name});
    final kinds = places.substring(places.indexOf('KINDS = {'), places.indexOf('INDOORS'));
    expect(RegExp(r'"(\w+)": "').allMatches(kinds).map((m) => m[1]).toSet(), {for (final k in PlaceKind.values) k.name});
    final equipment = places.substring(places.indexOf('EQUIPMENT = {'), places.indexOf('def camping'));
    expect(RegExp(r'"(\w)": \(').allMatches(equipment).map((m) => m[1]).toSet(), {for (final e in Equipment.values) e.letter});
  });
}
