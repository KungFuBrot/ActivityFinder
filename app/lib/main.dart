import 'dart:async';
import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

import 'around.dart';
import 'camping_page.dart';
import 'data.dart';
import 'events_page.dart';
import 'family_page.dart';
import 'ideas_page.dart';
import 'settings.dart';
import 'settings_page.dart';
import 'spots.dart';
import 'streaming_page.dart';
import 'texts.dart';
import 'ui.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.light,
    systemNavigationBarColor: Palette.surface,
    systemNavigationBarIconBrightness: Brightness.light,
  ));
  final folder = kIsWeb ? null : await getApplicationSupportDirectory();
  final data = AppData(folder: folder);
  final settings = Settings(folder: folder);
  final (towns, _) = await (Towns.load(), settings.load()).wait;
  unawaited(data.tidy());
  runApp(ActivityFinderApp(services: Services(data: data, settings: settings, towns: towns, locate: locatePhone)));
}

class ActivityFinderApp extends StatefulWidget {
  const ActivityFinderApp({super.key, required this.services});

  final Services services;

  @override
  State<ActivityFinderApp> createState() => _ActivityFinderAppState();
}

class _ActivityFinderAppState extends State<ActivityFinderApp> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeLocales(List<Locale>? locales) => setState(() {}); // the phone's language changed

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.services.settings,
    builder: (context, _) {
      final texts = widget.services.settings.textsFor(WidgetsBinding.instance.platformDispatcher.locale);
      return TextsScope(
        texts: texts,
        child: MaterialApp(
          title: 'ActivityFinder',
          debugShowCheckedModeBanner: false,
          theme: appTheme(),
          locale: Locale(texts.lang.name),
          supportedLocales: const [Locale('de'), Locale('en')],
          localizationsDelegates: GermanLabels.delegates,
          // On the website, filters and pages can also be pushed with the mouse.
          scrollBehavior: const MaterialScrollBehavior().copyWith(dragDevices: PointerDeviceKind.values.toSet()),
          // Lines that run across a whole computer screen are hard to read.
          builder: (context, child) => ColoredBox(
            color: Palette.background,
            child: Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 860), child: child)),
          ),
          home: HomePage(services: widget.services),
        ),
      );
    },
  );
}

class HomePage extends StatefulWidget {
  const HomePage({super.key, required this.services});

  final Services services;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> with WidgetsBindingObserver {
  final _pages = PageController();
  final _streaming = GlobalKey<StreamingPageState>();
  int _tab = 0;

  static const _streamingTab = 3;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _pages.dispose();
    super.dispose();
  }

  /// Back in the app, perhaps on another day: load what is no longer fresh.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    setState(() {});
    final Services(:data, :settings) = widget.services;
    if (settings.spot case final spot?) {
      unawaited(data.loadAround(spot, settings.radius));
      if (data.weatherAt(spot) != null) unawaited(data.loadWeather(spot));
    }
    if (data.streaming != null) unawaited(data.loadStreaming());
  }

  void _openKidsChart() {
    _pages.jumpToPage(_streamingTab);
    WidgetsBinding.instance.addPostFrameCallback((_) => _streaming.currentState?.show(kidsChart));
  }

  @override
  Widget build(BuildContext context) {
    final t = Texts.of(context), services = widget.services;
    final tabs = [
      (t('Entdecken', 'Discover'), 'ActivityFinder', Icons.explore_outlined, Icons.explore),
      (t('Familie', 'Family'), t('Für Familien', 'For families'), Icons.family_restroom_outlined, Icons.family_restroom),
      (t('Ideen', 'Ideas'), t('Ideen für den Tag', 'Ideas for the day'), Icons.lightbulb_outline, Icons.lightbulb),
      ('Streaming', t('Was läuft gerade?', 'What to watch'), Icons.live_tv_outlined, Icons.live_tv),
      ('Camping', t('Camping & Stellplätze', 'Camping & pitches'), Icons.cabin_outlined, Icons.cabin),
    ];
    return PopScope(
      canPop: _tab == 0, // back leads to the first tab before it leaves the app
      onPopInvokedWithResult: (popped, _) {
        if (!popped) _pages.jumpToPage(0);
      },
      child: Scaffold(
        appBar: AppBar(
          titleSpacing: 16,
          title: Row(children: [const SunMark(), const SizedBox(width: 10), Flexible(child: Text(tabs[_tab].$2, overflow: TextOverflow.ellipsis))]),
          actions: [
            IconButton(
              tooltip: t('Einstellungen', 'Settings'),
              icon: const Icon(Icons.settings_outlined),
              onPressed: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => SettingsPage(services: services))),
            ),
          ],
        ),
        body: PageView(
          controller: _pages,
          onPageChanged: (i) {
            FocusScope.of(context).unfocus();
            setState(() => _tab = i);
          },
          children: [
            EventsPage(services: services),
            FamilyPage(services: services, onStreaming: _openKidsChart),
            IdeasPage(services: services),
            StreamingPage(key: _streaming, services: services),
            CampingPage(services: services),
          ],
        ),
        bottomNavigationBar: NavigationBar(
          selectedIndex: _tab,
          onDestinationSelected: (i) => (i - _tab).abs() == 1 ? _pages.animateToPage(i, duration: const Duration(milliseconds: 250), curve: Curves.easeOut) : _pages.jumpToPage(i),
          destinations: [
            for (final (name, _, icon, selected) in tabs) NavigationDestination(icon: Icon(icon), selectedIcon: Icon(selected), label: name),
          ],
        ),
      ),
    );
  }
}
