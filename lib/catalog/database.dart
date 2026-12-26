import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path_provider/path_provider.dart';

part 'database.g.dart';

@DriftDatabase(include: {'tables.drift'})
class CatalogDatabase extends _$CatalogDatabase {
  CatalogDatabase(super.e);

  /// Base sur l'appareil, lue et écrite hors du fil de l'interface.
  factory CatalogDatabase.onDevice() => CatalogDatabase(
    LazyDatabase(() async {
      final folder = await getApplicationSupportDirectory();
      return NativeDatabase.createInBackground(
        File('${folder.path}/catalog.sqlite'),
        setup: (db) => db.execute('PRAGMA journal_mode = WAL'),
      );
    }),
  );

  @override
  int get schemaVersion => 1;
}
