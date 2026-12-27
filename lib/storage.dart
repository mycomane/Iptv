import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path_provider/path_provider.dart';

/// Base SQLite sur l'appareil, lue et écrite hors du fil de l'interface.
QueryExecutor openOnDevice(String name) => LazyDatabase(() async {
  final folder = await getApplicationSupportDirectory();
  return NativeDatabase.createInBackground(
    File('${folder.path}/$name.sqlite'),
    setup: (db) => db
      ..execute('PRAGMA journal_mode = WAL')
      // Une grosse mise à jour de liste ne doit pas laisser un journal aussi
      // gros sur l'appareil.
      ..execute('PRAGMA journal_size_limit = 4194304'),
  );
});
