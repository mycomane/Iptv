import 'package:drift/drift.dart';

import '../storage.dart';

part 'database.g.dart';

@DriftDatabase(include: {'tables.drift'})
class CatalogDatabase extends _$CatalogDatabase {
  CatalogDatabase(super.e);

  factory CatalogDatabase.onDevice() =>
      CatalogDatabase(openOnDevice('catalog'));

  @override
  int get schemaVersion => 1;
}
