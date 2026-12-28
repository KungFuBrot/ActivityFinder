import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import 'around.dart';
import 'data.dart';
import 'texts.dart';
import 'ui.dart';

/// Must match `version` in pubspec.yaml; a test checks that.
const appVersion = '1.2.0';

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key, required this.services});

  final Services services;

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  @override
  void initState() {
    super.initState();
    widget.services.data.loadIndex(); // for the list of sources
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable: widget.services.data, builder: (context, _) => _content(context, widget.services));

  Widget _content(BuildContext context, Services services) {
    final t = Texts.of(context), index = services.data.index;
    return Scaffold(
      appBar: AppBar(title: Text(t('Einstellungen', 'Settings'))),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
        children: [
          Text(t('Sprache', 'Language'), style: titleText),
          const SizedBox(height: 10),
          Choice<Lang?>(
            selected: services.settings.lang,
            options: {null: kIsWeb ? t('Automatisch', 'Automatic') : t('Wie das Handy', 'Like the phone'), Lang.de: 'Deutsch', Lang.en: 'English'},
            onChanged: (lang) => services.settings.lang = lang,
          ),
          if (!t.german)
            const Padding(padding: EdgeInsets.only(top: 10), child: Text('Titles and descriptions of events come from the organisers and are mostly in German.', style: mutedText)),
          const SizedBox(height: 24),
          Text(t('Datenschutz', 'Privacy'), style: titleText),
          const SizedBox(height: 6),
          Text(
            t(
              'Kein Konto, kein Tracking, keine Werbung. Dein Ort bleibt auf dem Gerät. Den Standort fragt die App nur ab, wenn du auf „Meinen Standort verwenden“ tippst.',
              'No account, no tracking, no ads. Your place stays on the device. The app only asks for your position when you tap “Use my position”.',
            ),
            style: const TextStyle(height: 1.5),
          ),
          const SizedBox(height: 8),
          Text(
            t(
              'Die App lädt Dateien für grobe Gebiete, mindestens etwa 70 mal 110 Kilometer groß, von GitHub, das Wetter für einen auf rund 10 Kilometer gerundeten Ort von Bright Sky, Poster von TMDB und Kartenbilder von OpenStreetMap. Diese Dienste sehen dabei die Internetadresse des Geräts.',
              "The app loads files for rough areas, at least about 70 by 110 kilometres each, from GitHub, the weather for a place rounded to about 10 kilometres from Bright Sky, posters from TMDB and map images from OpenStreetMap. These services see the device's internet address.",
            ),
            style: mutedText,
          ),
          const SizedBox(height: 24),
          Text(t('Quellen', 'Sources'), style: titleText),
          const SizedBox(height: 4),
          if (index != null) ...[
            Text(t('Stand der Daten: ${t.longDate(index.date)}', 'Data as of ${t.longDate(index.date)}'), style: mutedText),
            for (final s in index.sources.values) LinkButton('${s.name} (${s.licence}), ${t.number(s.count)}', s.url),
          ],
          LinkButton(t('OpenStreetMap (ODbL): Aktivitäten, Camping, Karte, Postleitzahlen', 'OpenStreetMap (ODbL): activities, camping, map, postal codes'), 'https://www.openstreetmap.org/copyright'),
          LinkButton(t('Deutscher Wetterdienst über Bright Sky', 'German weather service via Bright Sky'), 'https://brightsky.dev/'),
          LinkButton(t('Streaming-Charts: TMDB und JustWatch', 'Streaming charts: TMDB and JustWatch'), 'https://www.themoviedb.org/'),
          LinkButton(t('Orte: GeoNames (CC BY 4.0)', 'Towns: GeoNames (CC BY 4.0)'), 'https://www.geonames.org/'),
          const SizedBox(height: 8),
          Text(
            t('Texte sind gekürzt, Bereiche und „Familie“ ordnet die App selbst zu. Lizenz und Urheber einzelner Einträge stehen in deren Ansicht.', 'Texts are shortened; kinds and “Family” are assigned by the app itself. Licence and author of single entries are shown with them.'),
            style: mutedText,
          ),
          const SizedBox(height: 24),
          Row(
            children: [
              const SunMark(size: 40),
              const SizedBox(width: 12),
              Expanded(child: Text(t('ActivityFinder $appVersion\nEin privates Projekt.', 'ActivityFinder $appVersion\nA private project.'), style: const TextStyle(height: 1.45))),
            ],
          ),
          const SizedBox(height: 6),
          if (kIsWeb) LinkButton(t('Als App für Android holen', 'Get the Android app'), '$repoUrl#install') else LinkButton(t('Im Browser öffnen, auch am Computer', 'Open in the browser, also on a computer'), appSite),
          LinkButton(t('Neue Versionen und Quellcode', 'New versions and source code'), '$repoUrl/releases'),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 4)),
              onPressed: () => showLicensePage(context: context, applicationName: 'ActivityFinder', applicationVersion: appVersion),
              icon: const Icon(Icons.description_outlined, size: 18),
              label: Text(t('Lizenzen der verwendeten Software', 'Licences of the software used')),
            ),
          ),
        ],
      ),
    );
  }
}
