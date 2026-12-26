/// What the user has chosen. It stays on the phone.
library;

import 'dart:convert';
import 'dart:io';

import 'package:material_ui/material_ui.dart';

import 'spots.dart';
import 'store.dart';
import 'texts.dart';

class Settings extends ChangeNotifier {
  /// [folder] is where the choices are kept on the phone; the website keeps them in the browser.
  Settings({Directory? folder}) : _store = Store(folder);

  final Store _store;

  static const radii = [10, 25, 50, 100];

  Lang? _lang;
  Spot? _spot;
  int _radius = 25;

  /// null: like the phone.
  Lang? get lang => _lang;
  Spot? get spot => _spot;

  /// Kilometres around [spot].
  int get radius => _radius;

  Texts textsFor(Locale phone) => Texts(_lang ?? (phone.languageCode == 'de' ? Lang.de : Lang.en));

  Future<void> load() async {
    try {
      final saved = _store.read();
      if (saved == null) return;
      final json = jsonDecode(saved) as Map<String, dynamic>;
      _lang = Lang.values.asNameMap()[json['lang']];
      if (json['spot'] case final Map<String, dynamic> spot) _spot = Spot.fromJson(spot);
      if (radii.contains(json['radius'])) _radius = json['radius'] as int;
    } on Object catch (e) {
      debugPrint('settings: $e'); // damaged file: start with the defaults
    }
  }

  set lang(Lang? value) {
    _lang = value;
    _changed();
  }

  void search({Spot? spot, int? radius}) {
    _spot = spot ?? _spot;
    _radius = radius ?? _radius;
    _changed();
  }

  void _changed() {
    notifyListeners();
    try {
      _store.write(jsonEncode({if (_lang != null) 'lang': _lang!.name, if (_spot != null) 'spot': _spot!.toJson(), 'radius': _radius}));
    } on Object catch (e) {
      debugPrint('settings: $e');
    }
  }
}
