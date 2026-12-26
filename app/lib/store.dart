/// A place for the few settings: a file on the phone, the browser's own storage on the website.
library;

import 'dart:io';

import 'package:flutter/foundation.dart';

import 'store_none.dart' if (dart.library.js_interop) 'store_web.dart' as browser;

abstract class Store {
  /// For the phone in [folder], for the browser without one.
  factory Store(Directory? folder) => folder != null ? _FileStore(File('${folder.path}/settings.json')) : (kIsWeb ? _BrowserStore() : MemoryStore());

  String? read();
  void write(String text);
}

class _FileStore implements Store {
  _FileStore(this.file);
  final File file;

  @override
  String? read() => file.existsSync() ? file.readAsStringSync() : null;
  @override
  void write(String text) => file.writeAsStringSync(text, flush: true);
}

class _BrowserStore implements Store {
  @override
  String? read() => browser.read('settings');
  @override
  void write(String text) => browser.write('settings', text);
}

class MemoryStore implements Store {
  String? _text;

  @override
  String? read() => _text;
  @override
  void write(String text) => _text = text;
}
