/// What the user has chosen. It stays on the phone.
library;

import 'dart:convert';
import 'dart:io';

import 'package:material_ui/material_ui.dart';

import 'spots.dart';
import 'texts.dart';

class Settings extends ChangeNotifier {
  Settings({this.folder});

  /// Where the choices are kept; null in the browser preview.
  final Directory? folder;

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

  File? get _file => folder == null ? null : File('${folder!.path}/settings.json');

  Future<void> load() async {
    try {
      final file = _file;
      if (file == null || !file.existsSync()) return;
      final json = jsonDecode(await file.readAsString()) as Map<String, dynamic>;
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
      _file?.writeAsStringSync(jsonEncode({if (_lang != null) 'lang': _lang!.name, if (_spot != null) 'spot': _spot!.toJson(), 'radius': _radius}), flush: true);
    } on FileSystemException catch (e) {
      debugPrint('settings: $e');
    }
  }
}
