/// Everything that depends on the language: texts, numbers, dates and distances.
///
/// Texts stand where they are used, as pairs: `t('Suche', 'Search')`. So a missing
/// translation cannot happen, and both versions are always changed together.
library;

import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoLocalizations, DefaultCupertinoLocalizations;
import 'package:material_ui/material_ui.dart';

import 'days.dart';

enum Lang { de, en }

class Texts {
  const Texts(this.lang);

  final Lang lang;

  bool get german => lang == Lang.de;

  String call(String de, String en) => german ? de : en;

  /// 1234 -> "1.234" or "1,234"
  String number(int value) => '$value'.replaceAllMapped(RegExp(r'\B(?=(\d{3})+$)'), (_) => german ? '.' : ',');

  /// 7.85 -> "7,9" or "7.9"
  String decimal(double value) => value.toStringAsFixed(1).replaceAll('.', german ? ',' : '.');

  /// 0.4 -> "400 m", 3.26 -> "3,3 km", 42.1 -> "42 km"
  String distance(double km) {
    if (km < 0.95) return '${(km * 10).ceil() * 100}\u00a0m';
    return '${km < 10 ? decimal(km) : km.round()}\u00a0km';
  }

  // ---------------------------------------------------------------- dates

  static const _monthsDe = ['Januar', 'Februar', 'März', 'April', 'Mai', 'Juni', 'Juli', 'August', 'September', 'Oktober', 'November', 'Dezember'];
  static const _monthsEn = ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'];
  static const _daysDe = ['Montag', 'Dienstag', 'Mittwoch', 'Donnerstag', 'Freitag', 'Samstag', 'Sonntag'];
  static const _daysEn = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];

  String _month(String iso) => (german ? _monthsDe : _monthsEn)[int.parse(iso.substring(5, 7)) - 1];
  String weekday(String iso) => (german ? _daysDe : _daysEn)[DateTime.parse(iso.substring(0, 10)).weekday - 1];

  /// "2026-12-18" -> "18. Dezember 2026" or "18 December 2026"
  String longDate(String iso) => '${dayAndMonth(iso)} ${iso.substring(0, 4)}';
  String dayAndMonth(String iso) => '${int.parse(iso.substring(8, 10))}${german ? '.' : ''} ${_month(iso)}';

  /// "2026-12-18" -> "Fr 18.12." or "Fri 18 Dec"
  String shortDate(String iso) => german
      ? '${weekday(iso).substring(0, 2)} ${int.parse(iso.substring(8, 10))}.${int.parse(iso.substring(5, 7))}.'
      : '${weekday(iso).substring(0, 3)} ${int.parse(iso.substring(8, 10))} ${_month(iso).substring(0, 3)}';

  /// "Heute, Samstag", "Morgen, Sonntag", "Dienstag, 29. Dezember"
  String dayTitle(String iso, String today) {
    if (iso == today) return '${call('Heute', 'Today')}, ${weekday(iso)}';
    if (iso == plusDays(today, 1)) return '${call('Morgen', 'Tomorrow')}, ${weekday(iso)}';
    return '${weekday(iso)}, ${dayAndMonth(iso)}';
  }

  /// "2026-12-18T19:30" -> "19:30 Uhr" or "19:30"; empty without a time
  String time(String stamp) => stamp.length > 10 ? '${stamp.substring(11, 16)}${german ? '\u00a0Uhr' : ''}' : '';

  /// Opening hours from OpenStreetMap, made readable: "Mo-Fr 10:00-18:00; PH off"
  String hours(String osm) {
    var text = osm.replaceAll(RegExp(r'\s*;\s*'), '\n').replaceAll(RegExp(r',(?=\S)'), ', ');
    if (text.trim() == '24/7') return call('Immer geöffnet', 'Always open');
    final words = german ? _hoursDe : _hoursEn;
    text = text.replaceAllMapped(RegExp(r'\b(Mo|Tu|We|Th|Fr|Sa|Su|PH|SH|off|closed|Jan|Feb|Mar|Apr|May|Jun|Jul|Aug|Sep|Oct|Nov|Dec|sunrise|sunset|easter)\b'), (m) => words[m[1]] ?? m[1]!);
    return text.replaceAllMapped(RegExp(r'([\wäöü.])-(?=[\wäöü])'), (m) => '${m[1]}–').replaceAll('"', '');
  }

  static const _hoursDe = {
    'Tu': 'Di', 'We': 'Mi', 'Th': 'Do', 'Su': 'So', 'PH': 'Feiertage', 'SH': 'Schulferien', 'off': 'geschlossen', 'closed': 'geschlossen',
    'Mar': 'März', 'May': 'Mai', 'Oct': 'Okt', 'Dec': 'Dez', 'sunrise': 'Sonnenaufgang', 'sunset': 'Sonnenuntergang', 'easter': 'Ostern', //
  };
  static const _hoursEn = {'PH': 'public holidays', 'SH': 'school holidays', 'off': 'closed'};

  // ---------------------------------------------------------------- access

  static Texts of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<TextsScope>()!.texts;
}

class TextsScope extends InheritedWidget {
  const TextsScope({super.key, required this.texts, required super.child});

  final Texts texts;

  @override
  bool updateShouldNotify(TextsScope old) => old.texts.lang != texts.lang;
}

/// German labels for the few texts that come from Flutter itself, mostly for screen readers.
class GermanLabels extends DefaultMaterialLocalizations {
  const GermanLabels();

  static const delegates = <LocalizationsDelegate<Object>>[_LabelsDelegate(), _CupertinoDelegate()];

  @override
  String get backButtonTooltip => 'Zurück';
  @override
  String get closeButtonTooltip => 'Schließen';
  @override
  String get closeButtonLabel => 'Schließen';
  @override
  String get cancelButtonLabel => 'Abbrechen';
  @override
  String get okButtonLabel => 'OK';
  @override
  String get copyButtonLabel => 'Kopieren';
  @override
  String get cutButtonLabel => 'Ausschneiden';
  @override
  String get pasteButtonLabel => 'Einfügen';
  @override
  String get selectAllButtonLabel => 'Alles auswählen';
  @override
  String get modalBarrierDismissLabel => 'Schließen';
  @override
  String get licensesPageTitle => 'Lizenzen';
  @override
  String get viewLicensesButtonLabel => 'Lizenzen ansehen';
  @override
  String get expandedIconTapHint => 'Zuklappen';
  @override
  String get collapsedIconTapHint => 'Aufklappen';
  @override
  String get refreshIndicatorSemanticLabel => 'Aktualisieren';
  @override
  String licensesPackageDetailText(int licenseCount) => licenseCount == 1 ? '1 Lizenz' : '$licenseCount Lizenzen';
  @override
  String tabLabel({required int tabIndex, required int tabCount}) => 'Tab $tabIndex von $tabCount';
}

class _LabelsDelegate extends LocalizationsDelegate<MaterialLocalizations> {
  const _LabelsDelegate();

  @override
  bool isSupported(Locale locale) => locale.languageCode == 'de';
  @override
  Future<MaterialLocalizations> load(Locale locale) async => const GermanLabels();
  @override
  bool shouldReload(_LabelsDelegate old) => false;
}

/// Flutter insists on these for every language; the app uses no such widgets itself.
class _CupertinoDelegate extends LocalizationsDelegate<CupertinoLocalizations> {
  const _CupertinoDelegate();

  @override
  bool isSupported(Locale locale) => locale.languageCode == 'de';
  @override
  Future<CupertinoLocalizations> load(Locale locale) => DefaultCupertinoLocalizations.load(locale);
  @override
  bool shouldReload(_CupertinoDelegate old) => false;
}
