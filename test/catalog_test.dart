import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:iptv/catalog/catalog.dart';
import 'package:iptv/catalog/channel_name.dart';
import 'package:iptv/catalog/channel_versions.dart';
import 'package:iptv/catalog/database.dart';
import 'package:iptv/xtream/models.dart';

void main() {
  test('les versions d’une chaîne ont le même nom de base', () {
    (String, int) read(String name) {
      final parsed = ChannelName.parse(name);
      return (parsed.base, parsed.quality);
    }

    expect(read('FR| TF1 4K'), ('tf1', 4));
    expect(read('FR: TF1 UHD HEVC'), ('tf1', 3));
    expect(read('[FR] TF1 FHD'), ('tf1', 2));
    expect(read('|FR| TF1 ᴴᴰ'), ('tf1', 1));
    expect(read('TF1'), ('tf1', 0));
    expect(read('CA - Télé-Québec HD'), ('tele quebec', 1));
    expect(read('CA: RDS 2 HD'), ('rds 2', 1));
    expect(read('RDS - Info'), ('rds info', 0));
    expect(read('MTV Hits'), ('mtv hits', 0));
    expect(read('Canal+ Séries'), ('canal+ series', 0));
    expect(read('4K'), ('4k', 4));
    expect(read('★★★'), ('', 0));
  });

  group('copie locale', () {
    late Directory folder;
    late Catalog catalog;
    setUp(() async {
      folder = await Directory.systemTemp.createTemp('catalogue');
      catalog = Catalog(
        CatalogDatabase(
          NativeDatabase.createInBackground(File('${folder.path}/c.sqlite')),
        ),
      );
    });
    tearDown(() async {
      await catalog.close();
      await folder.delete(recursive: true);
    });

    Future<List<String>> find(String text) async => [
      for (final f in await catalog.search(text)) f.channel.name,
    ];

    Future<void> fill(List<String> names) => catalog.replace(
      const [
        LiveCategory(id: '1', name: 'Tout'),
        LiveCategory(id: '2', name: 'Vide'),
      ],
      [
        for (final (i, name) in names.indexed)
          LiveChannel(streamId: i, name: name, categoryId: '1'),
      ],
      DateTime.now(),
    );

    test('la recherche trouve ce qu’on tape vraiment', () async {
      await fill([
        'FR: TF1 Séries Films HD',
        'FR: TF1 HD',
        'CA: RDS 2 HD',
        'CA: RDS Info HD',
        'CA: Télé-Québec HD',
        'FR: TF1 4K',
        'CA: RDS HD',
      ]);
      expect(await find('tf1'), [
        'FR: TF1 4K',
        'FR: TF1 HD',
        'FR: TF1 Séries Films HD',
      ]);
      expect(await find('tf 1'), hasLength(3));
      expect(await find('rds2'), ['CA: RDS 2 HD']);
      expect((await find('RDS')).first, 'CA: RDS HD');
      expect(await find('tele que'), ['CA: Télé-Québec HD']);
      expect(await find('québec télé'), ['CA: Télé-Québec HD']);
      expect(await find('tf1 4k'), ['FR: TF1 4K']);
      for (final odd in ['', ' ', '"', '* OR', '(', 'a" NEAR b', "l'é-", '%']) {
        await find(odd);
      }
      expect(
        [for (final c in await catalog.categories().first) c.name],
        ['Tout'],
      );
    });

    test('versions : une par qualité, du même pays et du même coin', () async {
      LiveChannel ch(int id, String name, String category) =>
          LiveChannel(streamId: id, name: name, categoryId: category);
      final uhd = ch(1, 'FR| TF1 4K', 'a');
      await catalog.replace(
        const [
          LiveCategory(id: 'a', name: 'FRENCH | FRANCE 4K'),
          LiveCategory(id: 'b', name: 'FRENCH | CARRIBEAN'),
          LiveCategory(id: 'c', name: 'FRENCH | FRANCE HD'),
          LiveCategory(id: 'd', name: 'FRENCH | FRANCE VIP RAW'),
        ],
        [
          uhd,
          ch(2, 'FR| TF1 HD', 'b'),
          ch(3, 'FR| TF1 HD', 'c'),
          ch(4, 'FR| TF1 HD ᴿᴬᵂ', 'd'),
          ch(5, 'BE| TF1 FHD', 'c'),
          ch(6, 'FR| TF1 FHD ᴿᴬᵂ', 'd'),
          ch(7, 'FR| TF1 Séries Films HD', 'c'),
          ch(8, 'FR| TF1 UHD', 'a'),
        ],
        DateTime.now(),
      );
      final versions = await channelVersions(catalog, uhd);
      expect([for (final v in versions) v.streamId], [1, 6, 3]);
      final alone = ch(99, 'Inconnue', 'a');
      expect(await channelVersions(catalog, alone), [alone]);
    });

    test('40 000 chaînes : recherche instantanée', () async {
      final names = [
        for (var i = 0; i < 40000; i++)
          '${['FR', 'CA', 'US', 'UK'][i % 4]}: Chaîne ${i ~/ 4} '
              '${['4K', 'UHD', 'FHD', 'HD'][i % 4]}',
        'CA: RDS HD',
      ];
      final clock = Stopwatch()..start();
      await fill(names);
      final write = clock.elapsedMilliseconds;
      final times = <String, int>{};
      for (final text in ['c', 'ch', 'chaine 99', 'rds', '7']) {
        clock.reset();
        await find(text);
        times[text] = clock.elapsedMilliseconds;
      }
      clock.reset();
      await catalog.channels(const LiveCategory(id: '1', name: '')).first;
      // ignore: avoid_print
      print(
        'écriture $write ms, recherches $times ms, '
        'catégorie de 40 000 : ${clock.elapsedMilliseconds} ms, '
        'taille ${File('${folder.path}/c.sqlite').lengthSync() >> 20} Mo',
      );
      expect(times['rds'], lessThan(100));
      expect(times['chaine 99'], lessThan(200));
    });
  });
}
