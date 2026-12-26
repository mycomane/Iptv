import 'package:drift/drift.dart';

import '../storage.dart';

part 'database.g.dart';

@DriftDatabase(include: {'tables.drift', 'vod_tables.drift'})
class CatalogDatabase extends _$CatalogDatabase {
  CatalogDatabase(super.e);

  factory CatalogDatabase.onDevice() =>
      CatalogDatabase(openOnDevice('catalog'));

  @override
  int get schemaVersion => 2;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onUpgrade: (m, from, to) async {
      for (final entity in <DatabaseSchemaEntity>[
        titleLoads,
        titleCategories,
        titles,
        titlesByCategory,
        titlesByName,
        titleSearch,
        seriesSheets,
      ]) {
        await m.create(entity);
      }
    },
  );
}
