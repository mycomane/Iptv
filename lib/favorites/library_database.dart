import 'package:drift/drift.dart';

import '../storage.dart';

part 'library_database.g.dart';

/// Ce qui appartient à l'usager, à part du catalogue qu'on peut vider.
@DriftDatabase(
  include: {'tables.drift', '../vod/progress.drift', '../vod/my_list.drift'},
)
class LibraryDatabase extends _$LibraryDatabase {
  LibraryDatabase(super.e);

  factory LibraryDatabase.onDevice() =>
      LibraryDatabase(openOnDevice('library'));

  @override
  int get schemaVersion => 4;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onUpgrade: (m, from, to) async {
      if (from < 2) await m.create(progressEntries);
      if (from < 3) await m.create(homeCategories);
      await m.create(savedTitles);
    },
  );
}
