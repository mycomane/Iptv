import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:iptv/catalog/catalog.dart';
import 'package:iptv/catalog/database.dart';
import 'package:iptv/favorites/favorites.dart';
import 'package:iptv/favorites/library_database.dart';
import 'package:iptv/xtream/models.dart';

final _old = Uri.parse('http://ancien.example');
final _new = Uri.parse('http://nouveau.example');

LiveChannel _ch(int id, String name, {String cat = '1', String? epg}) =>
    LiveChannel(streamId: id, name: name, categoryId: cat, epgChannelId: epg);

void main() {
  late Catalog catalog;
  late LibraryDatabase library;
  late Favorites favorites;

  Future<void> settle() => pumpEventQueue(times: 50);

  Future<void> list(List<LiveChannel> channels) => catalog.replace(
    const [
      LiveCategory(id: '1', name: 'France'),
      LiveCategory(id: '2', name: 'Autre'),
    ],
    channels,
    DateTime.now(),
  );

  Future<void> connect(Uri server) async {
    favorites = Favorites(library, catalog, server);
    await settle();
  }

  /// Change de fournisseur, avec une nouvelle liste.
  Future<void> move(Uri server, List<LiveChannel> channels) async {
    favorites.dispose();
    await connect(server);
    await list(channels);
    await favorites.relink();
    await settle();
  }

  List<(int, FavoriteState)> state() => [
    for (final f in favorites.items) (f.channel.streamId, f.state),
  ];

  setUp(() async {
    catalog = Catalog(CatalogDatabase(NativeDatabase.memory()));
    library = LibraryDatabase(NativeDatabase.memory());
    await connect(_old);
  });
  tearDown(() async {
    favorites.dispose();
    await library.close();
    await catalog.close();
  });

  test(
    'nouveau fournisseur : retrouvés par nom, bon pays et qualité',
    () async {
      final tf1 = _ch(10, 'FR| TF1 4K');
      final rds = _ch(20, 'CA| RDS HD', epg: 'rds.ca');
      await list([tf1, rds]);
      await favorites.toggle(tf1);
      await favorites.toggle(rds);
      await settle();
      expect(state(), [(10, FavoriteState.ready), (20, FavoriteState.ready)]);

      favorites.dispose();
      await connect(_new);
      // Avant la nouvelle liste, l'ancien numéro ne doit surtout pas jouer.
      expect(state().map((s) => s.$2).toSet(), {FavoriteState.waiting});
      expect(favorites.contains(_ch(10, 'Autre chose')), isFalse);
      expect(await favorites.needsRelink(), isTrue);

      await move(_new, [
        _ch(10, 'Dessins animés'),
        _ch(11, 'BE| TF1 4K'),
        _ch(12, '[FR] TF1 HD'),
        _ch(13, '[FR] TF1 UHD ⁴ᴷ'),
        _ch(14, 'Le Réseau des sports', epg: 'rds.ca'),
      ]);
      expect(state(), [(13, FavoriteState.ready), (14, FavoriteState.ready)]);
      expect(await favorites.needsRelink(), isFalse);
    },
  );

  test('chaîne disparue : gardée, puis retrouvée ou remplacée', () async {
    final a = _ch(1, 'FR| Arte HD');
    final b = _ch(2, 'FR| Obscure TV');
    await list([a, b]);
    await favorites.toggle(a);
    await favorites.toggle(b);
    await move(_new, [_ch(1, 'BE| Obscure TV'), _ch(5, 'Autre')]);
    expect(state().map((s) => s.$2), [FavoriteState.lost, FavoriteState.lost]);
    expect(favorites.items.first.channel.name, 'FR| Arte HD');

    await favorites.replace(favorites.items.last, _ch(5, 'Autre'));
    await move(_new, [_ch(7, 'ARTE FHD'), _ch(5, 'Autre')]);
    expect(state(), [(7, FavoriteState.ready), (5, FavoriteState.ready)]);
  });

  test('même fournisseur : numéro changé, ou chaîne renommée', () async {
    final a = _ch(1, 'CNN HD');
    final b = _ch(2, 'Ciné Un');
    await list([a, b]);
    await favorites.toggle(a);
    await favorites.toggle(b);
    await move(_old, [_ch(1, 'Météo'), _ch(9, 'CNN HD'), _ch(2, 'Ciné Plus')]);
    expect(state(), [(9, FavoriteState.ready), (2, FavoriteState.ready)]);
    expect(favorites.items.last.channel.name, 'Ciné Plus');
  });

  test(
    'TF1 France, pas TF1 Caraïbes, quand les noms sont identiques',
    () async {
      final a = _ch(1, 'FR| TF1 HD');
      await list([a]);
      await favorites.toggle(a);
      await move(_new, [_ch(3, 'FR| TF1 HD', cat: '2'), _ch(4, 'FR| TF1 HD')]);
      expect(state(), [(4, FavoriteState.ready)]);
    },
  );
}
