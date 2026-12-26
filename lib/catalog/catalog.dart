import 'package:drift/drift.dart';

import '../vod/vod_catalog.dart';
import '../xtream/models.dart';
import 'channel_name.dart';
import 'database.dart';

/// Une chaîne trouvée par la recherche, avec le nom de sa catégorie.
typedef FoundChannel = ({LiveChannel channel, String? category});

/// Copie locale des listes du fournisseur. Les écrans ne lisent qu'elle.
class Catalog {
  Catalog(this._db);

  static const _maxResults = 200;

  final CatalogDatabase _db;

  late final vod = VodCatalog(_db);

  Stream<List<LiveCategory>> categories() => _db.usedCategories().watch().map(
    (rows) => [for (final r in rows) LiveCategory(id: r.id, name: r.name)],
  );

  Stream<List<LiveChannel>> channels(LiveCategory category) =>
      _db.channelsIn(category.id).watch().map((r) => r.map(_channel).toList());

  /// Dernière mise à jour réussie, ou `null` si la copie est vide.
  Future<DateTime?> refreshedAt() async {
    final value = await _db.lastRefresh().getSingleOrNull();
    return value == null ? null : DateTime.fromMillisecondsSinceEpoch(value);
  }

  Future<int> channelCount() => _db.channelCount().getSingle();

  Future<List<FoundChannel>> search(String text) async {
    final name = ChannelName.parse(text);
    if (name.words.isEmpty) return const [];
    // Entre guillemets, un mot n'est jamais lu comme un opérateur FTS5.
    final all = name.words.map((w) => '"$w"*').join(' AND ');
    final joined = '"${name.words.join()}"*';
    final rows = await _db
        .searchChannels('($all) OR $joined', name.base, _maxResults)
        .get();
    return [
      for (final row in rows)
        (channel: _channel(row.channels), category: row.categoryName),
    ];
  }

  Future<List<FoundChannel>> byStreamId(int id) =>
      _matching((c) => c.streamId.equals(id));

  Future<List<FoundChannel>> byEpgChannelId(String id) =>
      _matching((c) => c.epgChannelId.equals(id));

  Future<List<FoundChannel>> byBaseName(String name) =>
      _matching((c) => c.baseName.equals(name));

  Future<List<FoundChannel>> _matching(
    Expression<bool> Function(Channels) where,
  ) async => [
    for (final row
        in await _db.matchingChannels((channels, _) => where(channels)).get())
      (channel: _channel(row.channels), category: row.categoryName),
  ];

  Future<String?> categoryName(String? id) async =>
      id == null ? null : _db.categoryName(id).getSingleOrNull();

  /// Remplace toute la copie d'un coup : les écrans voient l'ancienne liste ou
  /// la nouvelle, jamais un mélange.
  Future<void> replace(
    List<LiveCategory> categories,
    List<LiveChannel> channels,
    DateTime at,
  ) => _db.transaction(() async {
    await _empty();
    await _db.batch((batch) {
      batch.insertAll(_db.categories, [
        for (final (i, c) in categories.indexed)
          CategoriesCompanion.insert(
            position: Value(i),
            id: c.id,
            name: c.name,
          ),
      ]);
      for (final (i, c) in channels.indexed) {
        final name = ChannelName.parse(c.name);
        batch
          ..insert(
            _db.channels,
            ChannelsCompanion.insert(
              position: Value(i),
              streamId: c.streamId,
              name: c.name,
              baseName: name.base,
              quality: name.quality,
              categoryId: Value(c.categoryId),
              logo: Value(c.logo),
              epgChannelId: Value(c.epgChannelId),
            ),
          )
          // Le nom d'un seul tenant fait trouver « RDS 2 » en tapant « rds2 ».
          ..customStatement(
            'INSERT INTO channel_search (rowid, words) VALUES (?, ?)',
            [i, '${name.words.join(' ')} ${name.base.replaceAll(' ', '')}'],
          );
      }
      batch.insert(
        _db.refreshes,
        RefreshesCompanion.insert(
          id: const Value(1),
          finishedAt: at.millisecondsSinceEpoch,
        ),
      );
    });
  });

  /// À appeler quand l'abonnement change.
  Future<void> clear() => _db.transaction(() async {
    await _empty();
    for (final table in <TableInfo<Table, Object?>>[
      _db.titleLoads,
      _db.titleCategories,
      _db.titles,
      _db.titleSearch,
      _db.seriesSheets,
    ]) {
      await _db.delete(table).go();
    }
  });

  Future<void> close() => _db.close();

  Future<void> _empty() async {
    await _db.delete(_db.categories).go();
    await _db.delete(_db.channels).go();
    await _db.delete(_db.channelSearch).go();
    await _db.delete(_db.refreshes).go();
  }

  static LiveChannel _channel(ChannelRow r) => LiveChannel(
    streamId: r.streamId,
    name: r.name,
    categoryId: r.categoryId,
    logo: r.logo,
    epgChannelId: r.epgChannelId,
  );
}
