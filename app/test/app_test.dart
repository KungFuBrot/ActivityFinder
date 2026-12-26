import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:activityfinder/around.dart';
import 'package:activityfinder/data.dart';
import 'package:activityfinder/main.dart';
import 'package:activityfinder/settings.dart';
import 'package:activityfinder/spots.dart';
import 'package:activityfinder/texts.dart';
import 'package:activityfinder/ui.dart';

final now = DateTime(2026, 12, 26, 11); // a Saturday

String body(Object value) => jsonEncode(value);

final answers = <String, String>{
  'index.json': body({
    'schema_version': 1,
    'generated_at': '2026-12-26T05:00:00Z',
    'tiles': {'events': ['49_12'], 'places': ['49_12'], 'camping': ['48_12', '44_10']},
    'categories': <String>[],
    'sources': {'by': {'name': 'BayernCloud', 'url': 'https://bayerncloud.digital/', 'licence': 'CC BY-SA 4.0', 'day': '2026-12-26', 'count': 6}},
  }),
  'events/49_12.json': body({
    'items': [
      {'n': 'Orgelkonzert im Dom', 'k': 'musik', 'y': 49.02, 'x': 12.1, 's': 'by', 'l': 'Dom', 'c': 'Regensburg', 'd': ['2026-12-26T19:00', '2026-12-28T19:00'], 'b': 'Festliche Musik.', 'u': 'https://example.org/'},
      {'n': 'Kindertheater Kasperl', 'k': 'buehne', 'y': 49.02, 'x': 12.11, 's': 'by', 'c': 'Regensburg', 'd': ['2026-12-27T15:00'], 'f': 1, 'g': 1},
      {'n': 'Eishockey: Eisbären', 'k': 'sport', 'y': 49.03, 'x': 12.13, 's': 'by', 'c': 'Regensburg', 'd': ['2026-12-29T19:30']},
      {'n': 'Krippenausstellung', 'k': 'kunst', 'y': 49.01, 'x': 12.09, 's': 'by', 'c': 'Regensburg', 'r': ['2026-12-01', '2027-01-06'], 'a': 1},
      {'n': 'Weit weg', 'k': 'musik', 'y': 49.9, 'x': 12.9, 's': 'by', 'd': ['2026-12-27']},
      {'n': 'Neujahrslauf', 'k': 'sport', 'y': 49.0, 'x': 12.1, 's': 'by', 'd': ['2027-01-20']},
      {'n': 'Vortrag Sterne', 'k': 'kurse', 'y': 49.0, 'x': 12.1, 's': 'by', 'd': ['2026-12-30T18:00']},
    ],
  }),
  'places/49_12.json': body({
    'items': [
      {'n': 'Westbad', 'k': 'bad', 'y': 49.03, 'x': 12.06, 'c': 'Regensburg', 'h': 'Mo-Su 10:00-21:00', 'i': 1},
      {'n': 'Spielplatz am Fluss', 'k': 'spielplatz', 'y': 49.02, 'x': 12.1, 'c': 'Regensburg'},
      {'n': 'Tierpark', 'k': 'zoo', 'y': 49.1, 'x': 12.1, 'c': 'Regensburg'},
      {'n': 'Etwas Neues', 'k': 'unbekannt', 'y': 49.1, 'x': 12.1},
    ],
  }),
  'camping/48_12.json': body({
    'items': [
      {'n': 'Azur Camping', 'k': 'camp', 'y': 49.03, 'x': 12.06, 'c': 'Regensburg', 'cc': 'DE', 'o': 'tesd', 'tel': '+49 941 1234567', 'cap': 120},
      {'n': 'Stellplatz Donau', 'k': 'van', 'y': 49.02, 'x': 12.12, 'c': 'Regensburg', 'cc': 'DE', 'o': 'e', 'g': 1},
    ],
  }),
  'camping/44_10.json': body({
    'items': [
      {'n': 'Camping Lido', 'k': 'camp', 'y': 45.61234, 'x': 10.71234, 'c': 'Bardolino', 'cc': 'IT', 'o': 'tesb', 'tel': '+39 045 1234567', 'cap': 300},
    ],
  }),
  'camping_names.json': body({
    'items': [
      ['Azur Camping', 0, 49.03, 12.06, 'Regensburg', 'DE', 'tesd', 0, 0, 0],
      ['Stellplatz Donau', 1, 49.02, 12.12, 'Regensburg', 'DE', 'e', 1, 0, 0],
      ['Camping Lido', 0, 45.6123, 10.7123, 'Bardolino', 'IT', 'tesb', 0, 4, 0],
    ],
  }),
  'data.json': body({
    'generated': '2026-12-26T05:00:00Z',
    'collections': [
      {'id': 'top', 'name': 'Aktuell top', 'icon': '⭐', 'movies': ['m1'], 'series': ['t1'], 'available': {'m1': ['netflix']}},
      {'id': 'kinder', 'name': 'Kinder ab 4', 'icon': '🧸', 'description': 'Handverlesen', 'movies': ['m2'], 'series': <String>[]},
    ],
    'services': [{'id': 'netflix', 'name': 'Netflix', 'logo': null, 'movies': ['m1', 'fehlt'], 'series': ['t1']}],
    'titles': {
      'm1': {'title': 'Großer Film', 'year': 2026, 'rating': 8.4, 'poster': null, 'overview': 'Worum es geht.', 'url': 'https://www.themoviedb.org/movie/1'},
      'm2': {'title': 'Kleiner Bär', 'year': 2020, 'rating': null, 'poster': null, 'overview': '', 'url': null},
      't1': {'title': 'Lange Serie', 'year': 2024, 'rating': 7.0, 'poster': null, 'overview': '', 'url': null},
    },
  }),
  'weather': body({
    'weather': [
      for (final day in ['2026-12-26', '2026-12-27'])
        for (var h = 0; h < 24; h++) {'timestamp': '${day}T${h.toString().padLeft(2, '0')}:00:00+01:00', 'temperature': 6, 'precipitation': 1.2, 'icon': 'rain'},
    ],
  }),
};

late Towns towns;
final europe = Towns([
  Town('Venedig', '', '', 45.4371, 12.3326, local: 'Venezia', country: 'IT'),
  Town('Gardasee', '', '', 45.6667, 10.6833, local: 'Lago di Garda', country: 'IT', region: true),
]);
const regensburg = Spot('Regensburg', 49.0178, 12.0989, state: 'BY');

void main() {
  late AppData data;
  late Settings settings;
  late List<Uri> asked;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    towns = await Towns.load();
  });

  http.Client client({bool online = true}) => MockClient((request) async {
    asked.add(request.url);
    final key = answers.keys.where(request.url.path.endsWith).firstOrNull;
    return online && key != null ? http.Response.bytes(utf8.encode(answers[key]!), 200) : http.Response('', 404);
  });

  Future<void> start(WidgetTester tester, {Spot? spot = regensburg, bool online = true, Lang lang = Lang.de, Size size = const Size(360, 740), double text = 1, Locate? locate}) async {
    tester.view
      ..physicalSize = size * 2
      ..devicePixelRatio = 2;
    tester.platformDispatcher.textScaleFactorTestValue = text;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    asked = [];
    data = AppData(client: client(online: online), clock: () => now, onTheSide: <M, R>(work, input) async => work(input));
    settings = Settings()..lang = lang;
    if (spot != null) settings.search(spot: spot);
    await tester.pumpWidget(ActivityFinderApp(services: Services(data: data, settings: settings, towns: towns, locate: locate ?? (_) async => throw const NoPosition('Kein Standort'), europe: () async => europe)));
    await tester.pumpAndSettle();
  }

  Future<void> tab(WidgetTester tester, int index) async {
    await tester.tap(find.descendant(of: find.byType(NavigationBar), matching: find.byType(NavigationDestination)).at(index));
    await tester.pumpAndSettle();
  }

  Future<void> tapOn(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  testWidgets('first start: choose a town, then see what is on', (tester) async {
    await start(tester, spot: null);
    expect(find.text('Wo suchst du?'), findsOneWidget);
    expect(asked, isEmpty);
    await tester.enterText(find.byType(TextField), 'regensb');
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ListTile, 'Regensburg'));
    await tester.pumpAndSettle();
    expect(find.text('Heute, Samstag'), findsOneWidget);
    expect(find.text('Orgelkonzert im Dom'), findsOneWidget);
    expect(find.text('Weit weg'), findsNothing);
  });

  testWidgets('the position is only asked for on request, and a refusal is explained', (tester) async {
    await start(tester, spot: null);
    await tester.tap(find.text('Meinen Standort verwenden'));
    await tester.pumpAndSettle();
    expect(find.text('Kein Standort'), findsOneWidget);
    expect(settings.spot, null);
  });

  testWidgets('requests never contain the exact position', (tester) async {
    await start(tester, spot: null, locate: (_) async => (lat: 49.017432, lon: 12.098765));
    await tester.tap(find.text('Meinen Standort verwenden'));
    await tester.pumpAndSettle();
    await tab(tester, 2);
    expect(settings.spot!.name, 'Regensburg');
    expect(asked, isNotEmpty);
    expect(asked.where((u) => '$u'.contains('49.01') || '$u'.contains('12.09')), isEmpty);
    expect(asked.singleWhere((u) => u.host == 'api.brightsky.dev').queryParameters, containsPair('lat', '49.0'));
  });

  testWidgets('events are filtered by period and kind', (tester) async {
    await start(tester);
    expect(find.textContaining('1 Angebot läuft'), findsOneWidget);
    await tapOn(tester, find.widgetWithText(Pill, 'Sport'));
    expect(find.text('Eishockey: Eisbären'), findsOneWidget);
    expect(find.text('Orgelkonzert im Dom'), findsNothing);
    expect(find.text('Neujahrslauf'), findsNothing); // later than seven days
    await tapOn(tester, find.widgetWithText(Pill, 'Alle'));
    await tester.scrollUntilVisible(find.text('Neujahrslauf'), 200, scrollable: find.byWidgetPredicate((w) => w is Scrollable && w.axisDirection == AxisDirection.down).first);
    await tapOn(tester, find.widgetWithText(Pill, 'Heute'));
    expect(find.text('Nichts gefunden'), findsOneWidget);
  });

  testWidgets('an event opens with all dates, distance and source', (tester) async {
    await start(tester);
    await tapOn(tester, find.text('Orgelkonzert im Dom'));
    expect(find.textContaining('Montag, 28. Dezember'), findsOneWidget);
    expect(find.text('Festliche Musik.'), findsOneWidget);
    expect(find.textContaining('BayernCloud, CC BY-SA 4.0'), findsOneWidget);
    expect(find.text('Website'), findsOneWidget);
  });

  testWidgets('activities: unknown kinds are left out, playgrounds only on request', (tester) async {
    await start(tester);
    await tapOn(tester, find.text('Aktivitäten'));
    expect(find.text('Westbad'), findsOneWidget);
    expect(find.text('Spielplatz am Fluss'), findsNothing);
    expect(find.text('Etwas Neues'), findsNothing);
    await tapOn(tester, find.widgetWithText(Pill, 'Spielplätze'));
    expect(find.text('Spielplatz am Fluss'), findsOneWidget);
    expect(find.text('Westbad'), findsNothing);
  });

  testWidgets('family: only what is for children, and the way to the sofa', (tester) async {
    await start(tester);
    await tab(tester, 1);
    expect(find.text('Kindertheater Kasperl'), findsOneWidget);
    expect(find.text('Orgelkonzert im Dom'), findsNothing);
    await tapOn(tester, find.text('Für den Sofa-Nachmittag'));
    expect(find.text('Was läuft gerade?'), findsOneWidget);
    expect(find.text('Handverlesen'), findsOneWidget);
    expect(find.text('Kleiner Bär'), findsWidgets);
  });

  testWidgets('ideas follow the weather', (tester) async {
    await start(tester);
    await tab(tester, 2);
    expect(find.text('Heute: 6\u00a0°C, nass'), findsOneWidget);
    expect(find.text('Eher etwas für drinnen.'), findsOneWidget);
    expect(find.text('Heute in deiner Nähe'), findsOneWidget);
    await tapOn(tester, find.text('Neu mischen'));
    expect(find.text('Ideen für heute'), findsOneWidget);
  });

  testWidgets('streaming: services, series and details', (tester) async {
    await start(tester, spot: null);
    await tab(tester, 3);
    await tapOn(tester, find.text('Netflix').first);
    expect(find.text('Großer Film'), findsWidgets);
    await tapOn(tester, find.text('Serien'));
    expect(find.text('Lange Serie'), findsWidgets);
    await tapOn(tester, find.text('Filme'));
    await tapOn(tester, find.text('Großer Film').last);
    expect(find.text('Worum es geht.'), findsOneWidget);
    expect(find.text('Mehr bei TMDB'), findsOneWidget);
  });

  testWidgets('camping: radius and equipment, only the files for the area', (tester) async {
    await start(tester);
    await tab(tester, 4);
    expect(find.text('2 Plätze'), findsOneWidget);
    await tapOn(tester, find.widgetWithText(Pill, 'Hunde erlaubt'));
    expect(find.text('Azur Camping'), findsOneWidget);
    expect(find.text('Stellplatz Donau'), findsNothing);
    expect([for (final u in asked) if (u.path.contains('camping')) u.path.split('/data/').last], ['camping/48_12.json']);
  });

  testWidgets('camping in Italy: found by lake, with country and a wider radius', (tester) async {
    await start(tester);
    await tab(tester, 4);
    await tapOn(tester, find.text('Regensburg').first);
    await tester.enterText(find.byType(TextField).last, 'garda');
    await tester.pumpAndSettle();
    expect(find.text('Lago di Garda · Italien'), findsOneWidget);
    await tester.tap(find.widgetWithText(ListTile, 'Gardasee'));
    await tester.pumpAndSettle();
    expect(find.text('100 km'), findsOneWidget);
    expect(find.text('Camping Lido'), findsOneWidget);
    expect(find.text('Bardolino, Italien'), findsOneWidget);
    await tab(tester, 0);
    expect(find.text('Orgelkonzert im Dom'), findsOneWidget); // the other pages stay where they were
  });

  testWidgets('camping by name works without a place', (tester) async {
    await start(tester, spot: null);
    await tab(tester, 4);
    expect(find.text('Wohin soll es gehen?'), findsOneWidget);
    expect(asked, isEmpty);
    await tester.enterText(find.byType(TextField), 'lido');
    await tester.pumpAndSettle();
    expect(find.text('1 Platz'), findsOneWidget);
    await tapOn(tester, find.text('Camping Lido')); // the list of names knows no phone number, the file of the area does
    expect(find.text('300 Plätze'), findsOneWidget);
    expect(find.text('Anrufen'), findsOneWidget);
    expect(find.textContaining('entfernt'), findsNothing);
  });

  testWidgets('without internet the app says so and offers another try', (tester) async {
    await start(tester, online: false);
    expect(find.text('Keine Verbindung'), findsOneWidget);
    expect(find.text('Nochmal versuchen'), findsOneWidget);
    await tab(tester, 3);
    expect(find.text('Keine Verbindung'), findsOneWidget);
  });

  testWidgets('an area without a calendar is not shown as an empty one', (tester) async {
    await start(tester, spot: const Spot('Kassel', 51.31, 9.49));
    expect(find.text('Hier fehlt noch ein Veranstaltungskalender'), findsOneWidget);
  });

  // Overflowing texts make a widget test fail, so walking through the pages is the check.
  for (final (name, size, text, lang) in [
    ('small phone, large text', const Size(320, 640), 1.6, Lang.de),
    ('English', const Size(360, 740), 1.0, Lang.en),
    ('tablet', const Size(900, 1200), 1.0, Lang.de),
  ]) {
    testWidgets('every page fits: $name', (tester) async {
      await start(tester, size: size, text: text, lang: lang);
      for (var i = 0; i < 5; i++) {
        await tab(tester, i);
        await tester.drag(find.byType(CustomScrollView).last, const Offset(0, -600));
        await tester.pumpAndSettle();
      }
      await tester.tap(find.byIcon(Icons.settings_outlined));
      await tester.pumpAndSettle();
      expect(find.text(lang == Lang.de ? 'Datenschutz' : 'Privacy'), findsOneWidget);
    });
  }

  test('files are kept on the phone and used without internet', () async {
    asked = [];
    final folder = Directory.systemTemp.createTempSync('activityfinder');
    addTearDown(() => folder.deleteSync(recursive: true));
    final first = AppData(client: client(), folder: folder, clock: DateTime.now);
    expect(await first.loadAround(regensburg, 25), true);
    final later = AppData(client: client(online: false), folder: folder, clock: () => DateTime.now().add(const Duration(days: 3)));
    expect(await later.loadAround(regensburg, 25), true);
    expect(later.eventsNear(regensburg, 25).length, 6);
    expect(later.offline, true);
    final saved = Settings(folder: folder)..search(spot: regensburg, radius: 50);
    final again = Settings(folder: folder);
    await again.load();
    expect((again.spot!.name, again.radius), (saved.spot!.name, 50));
  });
}
