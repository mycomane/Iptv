import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:iptv/catalog/catalog.dart';
import 'package:iptv/catalog/database.dart';
import 'package:iptv/favorites/favorites.dart';
import 'package:iptv/favorites/library_database.dart';
import 'package:iptv/sync/sync.dart';
import 'package:iptv/sync/sync_code.dart';
import 'package:iptv/sync/sync_server.dart';
import 'package:iptv/vod/models.dart';
import 'package:iptv/vod/my_list.dart';
import 'package:iptv/vod/watching.dart';
import 'package:iptv/xtream/models.dart';

/// Les deux fonctions de supabase/synchro.sql, en mémoire. Avec SYNC_TEST_URL,
/// les mêmes essais passent par un vrai serveur.
class FakeCloud {
  final carnets =
      <String, ({List<int> seq, Map<String, List<Object>> notes})>{};
  final seen = StringBuffer();
  bool down = false;

  /// Carnets ouverts sur le vrai serveur, à effacer après l'essai.
  final tokens = <String>{};

  Future<void> clean() async {
    for (final token in tokens) {
      final answer = await http.post(
        Uri.parse('$real/rest/v1/rpc/trivue_effacer'),
        headers: {
          'apikey': Platform.environment['SYNC_TEST_KEY'] ?? '',
          'Content-Type': 'application/json',
        },
        body: jsonEncode({'p_token': token}),
      );
      expect(answer.statusCode, 204);
    }
  }

  static final real = Platform.environment['SYNC_TEST_URL'];

  SyncServer connect() => SyncServer(
    httpClient: MockClient((request) async {
      if (down) throw const SocketException('coupé');
      seen.writeln(request.body);
      if (real case final url?) {
        tokens.add((jsonDecode(request.body) as Map)['p_token'] as String);
        return http.post(
          Uri.parse('$url${request.url.path}'),
          headers: {
            'apikey': Platform.environment['SYNC_TEST_KEY'] ?? '',
            'Content-Type': 'application/json',
          },
          body: request.body,
        );
      }
      final p = jsonDecode(request.body) as Map<String, dynamic>;
      final result = request.url.path.endsWith('trivue_effacer')
          ? carnets.remove(p['p_token']) == null
                ? null
                : null
          : _sync(p);
      return http.Response.bytes(utf8.encode(jsonEncode(result)), 200);
    }),
    url: 'http://synchro.example',
    key: 'cle',
  );

  Object _sync(Map<String, dynamic> p) {
    final token = p['p_token'] as String;
    if (p['p_create'] as bool) {
      carnets.putIfAbsent(token, () => (seq: [0], notes: {}));
    }
    final carnet = carnets[token];
    if (carnet == null) return {'unknown': true};
    final taken = <String>{}, beaten = <String>{};
    for (final n in (p['p_notes'] as List).cast<Map<String, dynamic>>()) {
      final name = n['name'] as String;
      final at = n['at'] as int;
      final old = carnet.notes[name];
      if (old == null || at > (old[1] as int)) {
        carnet.notes[name] = [n['body'] as String, at, ++carnet.seq[0]];
        taken.add(name);
      } else {
        beaten.add(name);
      }
    }
    final since = p['p_since'] as int;
    final out =
        carnet.notes.entries
            .where(
              (e) =>
                  !taken.contains(e.key) &&
                  ((e.value[2] as int) > since || beaten.contains(e.key)),
            )
            .toList()
          ..sort((a, b) => (a.value[2] as int).compareTo(b.value[2] as int));
    final page = out.take(500);
    final more = out.length > 500;
    return {
      'notes': [
        for (final e in page)
          {'name': e.key, 'body': e.value[0], 'at': e.value[1]},
      ],
      'more': more,
      'seq': more ? page.last.value[2] : carnet.seq[0],
    };
  }
}

class _Key implements SyncKey {
  String? code;
  @override
  Future<String?> load() async => code;
  @override
  Future<void> save(String? value) async => code = value;
}

/// Un appareil complet : ses listes, son catalogue, sa synchro.
class Device {
  Device(FakeCloud cloud, [String server = 'http://fournisseur.example:80'])
    : server = Uri.parse(server) {
    favorites = Favorites(library, catalog, this.server);
    list = MyList(library, catalog.vod, this.server);
    watching = Watching(library, catalog.vod, this.server);
    sync = Sync(library, this.server, server: cloud.connect(), store: key)
      ..relink = favorites.relink;
  }

  final Uri server;
  final library = LibraryDatabase(NativeDatabase.memory());
  final catalog = Catalog(CatalogDatabase(NativeDatabase.memory()));
  final key = _Key();
  late final Favorites favorites;
  late final MyList list;
  late final Watching watching;
  late final Sync sync;

  Future<List<String>> channels() async {
    await pumpEventQueue(times: 50);
    return [for (final f in favorites.items) f.channel.name];
  }

  Future<List<String>> titles([TitleKind kind = TitleKind.movie]) async => [
    for (final s in await list.of(kind).first) s.title.name,
  ];

  Future<void> play(VodTitle title, int minutes, [Episode? episode]) =>
      watching.save(
        VodItem(title, episode),
        Duration(minutes: minutes),
        const Duration(minutes: 100),
      );

  Future<int?> at(VodTitle title, [Episode? episode]) async =>
      (await watching.last(VodItem(title, episode)))?.position.inMinutes;

  Future<void> close() async {
    sync.dispose();
    favorites.dispose();
    await library.close();
    await catalog.close();
  }
}

LiveChannel _ch(int id, String name) => LiveChannel(
  streamId: id,
  name: name,
  logo: 'http://fournisseur.example:80/logo/$id.png',
);
VodTitle _movie(int id, String name) => VodTitle(
  kind: TitleKind.movie,
  id: id,
  name: name,
  poster: 'https://image.example/$id.jpg',
  extension: 'mkv',
);

void main() {
  late FakeCloud cloud;
  late Device tv, phone;
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  setUp(() {
    cloud = FakeCloud();
    tv = Device(cloud);
    phone = Device(cloud);
  });
  tearDown(() async {
    await cloud.clean();
    await tv.close();
    await phone.close();
  });

  Future<void> link() async {
    expect(await tv.sync.create(), isNull);
    expect(await phone.sync.join(tv.sync.code!.toLowerCase()), isNull);
    expect(phone.sync.error, isNull);
  }

  Future<void> both() async {
    await tv.sync.run();
    await phone.sync.run();
    await tv.sync.run();
    expect(tv.sync.error ?? phone.sync.error, isNull);
  }

  test('le code se recopie, et un mauvais code est refusé', () async {
    final code = SyncCode.create();
    expect(code.text, matches(RegExp(r'^([0-9A-Z]{4}-){4}[0-9A-Z]{4}$')));
    expect(SyncCode.parse(' ${code.text.toLowerCase()} ')?.token, code.token);
    expect(
      SyncCode.parse('oil0-0000-0000-0000-0000')?.text,
      startsWith('0110'),
    );
    expect(SyncCode.parse('trop court'), isNull);
    expect(await phone.sync.join('0000'), contains('20'));
    expect(
      await phone.sync.join(SyncCode.create().text),
      contains('n’existe pas'),
    );
    expect(phone.key.code, isNull);
    final sealed = await code.seal('a', 'secret');
    expect(await code.open('a', sealed), 'secret');
    expect(await code.open('b', sealed), isNull);
    expect(await SyncCode.create().open('a', sealed), isNull);
  });

  test('l’iPhone neuf reçoit tout, dans l’ordre', () async {
    await tv.favorites.toggle(_ch(1, 'RDS'));
    await tv.favorites.toggle(_ch(2, 'TVA'));
    await tv.favorites.toggle(_ch(3, 'Noovo'));
    await tv.channels();
    await tv.favorites.move(tv.favorites.items[2], 0);
    await tv.list.toggle(_movie(1, 'Alpha'));
    await tv.play(_movie(2, 'Beta'), 40);
    await link();
    expect(await phone.channels(), ['Noovo', 'RDS', 'TVA']);
    expect(phone.favorites.items.first.state, FavoriteState.ready);
    expect(
      phone.favorites.items.first.channel.logo,
      'http://fournisseur.example/logo/3.png',
    );
    expect(await phone.titles(), ['Alpha']);
    expect(await phone.at(_movie(2, 'Beta')), 40);
  });

  test(
    'chaque changement passe dans les deux sens, retraits compris',
    () async {
      await tv.favorites.toggle(_ch(1, 'RDS'));
      await tv.favorites.toggle(_ch(2, 'TVA'));
      await link();
      await phone.channels();
      await phone.favorites.move(phone.favorites.items[1], 0);
      await phone.list.toggle(_movie(1, 'Alpha'));
      await phone.play(_movie(2, 'Beta'), 10);
      await phone.sync.run();
      await tv.sync.run();
      expect(await tv.channels(), ['TVA', 'RDS']);
      expect(await tv.titles(), ['Alpha']);
      expect(await tv.at(_movie(2, 'Beta')), 10);

      await tv.favorites.toggle(_ch(1, 'RDS'));
      await tv.list.toggle(_movie(1, 'Alpha'));
      await tv.play(_movie(2, 'Beta'), 55);
      await tv.watching.remove(VodItem(_movie(2, 'Beta')));
      await tv.sync.run();
      await phone.sync.run();
      expect(await phone.channels(), ['TVA']);
      expect(await phone.titles(), isEmpty);
      expect(await phone.at(_movie(2, 'Beta')), 55);
      expect(await phone.watching.continuing(TitleKind.movie).first, isEmpty);
    },
  );

  test('deux appareils déjà remplis : rien de perdu, rien en double', () async {
    await tv.favorites.toggle(_ch(1, 'RDS'));
    await tv.favorites.toggle(_ch(2, 'TVA'));
    await tv.play(_movie(1, 'Alpha'), 10);
    await phone.favorites.toggle(_ch(3, 'Noovo'));
    await phone.favorites.toggle(_ch(1, 'RDS'));
    await Future<void>.delayed(const Duration(milliseconds: 5));
    await phone.play(_movie(1, 'Alpha'), 30);
    await phone.list.toggle(_movie(2, 'Beta'));
    await link();
    await both();
    expect(await phone.channels(), ['RDS', 'TVA', 'Noovo']);
    expect(await tv.channels(), ['RDS', 'TVA', 'Noovo']);
    expect(await tv.at(_movie(1, 'Alpha')), 30);
    expect(await phone.at(_movie(1, 'Alpha')), 30);
    expect(await tv.titles(), ['Beta']);
  });

  test('la même chaîne ajoutée des deux côtés hors ligne', () async {
    await link();
    await tv.favorites.toggle(_ch(1, 'RDS'));
    await phone.favorites.toggle(_ch(1, 'RDS'));
    await both();
    await both();
    expect(await tv.channels(), ['RDS']);
    expect(await phone.channels(), ['RDS']);
  });

  test('hors ligne : le plus récent gagne au retour', () async {
    await tv.play(_movie(1, 'Alpha'), 10);
    await link();
    cloud.down = true;
    await tv.play(_movie(1, 'Alpha'), 20);
    await tv.sync.run();
    expect(tv.sync.error, contains('injoignable'));
    await Future<void>.delayed(const Duration(milliseconds: 5));
    await phone.play(_movie(1, 'Alpha'), 35);
    await phone.sync.run();
    cloud.down = false;
    await phone.sync.run();
    await both();
    expect(await tv.at(_movie(1, 'Alpha')), 35);
    expect(await phone.at(_movie(1, 'Alpha')), 35);
  });

  test('ni l’abonnement ni un titre ne partent en clair', () async {
    await tv.favorites.toggle(_ch(1, 'RDS'));
    await tv.list.toggle(_movie(1, 'Alpha'));
    await link();
    final sent = '${cloud.seen}';
    for (final word in ['RDS', 'Alpha', 'fournisseur', tv.sync.code!]) {
      expect(sent, isNot(contains(word)));
    }
    // Même déchiffrée, une note ne dit pas l'adresse du fournisseur.
    for (final row in await tv.library.select(tv.library.syncNotes).get()) {
      expect(row.body, isNot(contains('fournisseur.example')));
    }
  });

  test('rien de neuf : rien n’est renvoyé', () async {
    await tv.favorites.toggle(_ch(1, 'RDS'));
    await tv.play(_movie(1, 'Alpha'), 10);
    await link();
    await both();
    cloud.seen.clear();
    await both();
    for (final line in const LineSplitter().convert('${cloud.seen}')) {
      expect((jsonDecode(line) as Map)['p_notes'], isEmpty);
    }
  });

  test('beaucoup de reprises passent en plusieurs fois', () async {
    for (var i = 0; i < 620; i++) {
      await tv.play(_movie(i, 'Film numéro $i'), 10);
    }
    await link();
    expect(
      (await phone.library.select(phone.library.progressEntries).get()).length,
      620,
    );
    await both();
  });

  test(
    'un autre fournisseur : la chaîne est retrouvée, sans va-et-vient',
    () async {
      final other = Device(cloud, 'http://autre.example');
      addTearDown(other.close);
      await other.catalog.replace(
        const [LiveCategory(id: '1', name: 'Sports')],
        const [LiveChannel(streamId: 77, name: 'CA| RDS HD', categoryId: '1')],
        DateTime.now(),
      );
      await tv.favorites.toggle(_ch(1, 'RDS'));
      await tv.favorites.toggle(_ch(2, 'TVA'));
      await tv.sync.create();
      await other.sync.join(tv.sync.code!);
      expect(await other.channels(), ['CA| RDS HD', 'TVA']);
      expect(other.favorites.items.first.channel.streamId, 77);
      expect(other.favorites.items.last.state, FavoriteState.lost);
      cloud.seen.clear();
      await other.sync.run();
      await tv.sync.run();
      expect('${cloud.seen}', isNot(contains('"body"')));
      expect(await tv.channels(), ['RDS', 'TVA']);
      expect(tv.favorites.items.first.channel.streamId, 1);
    },
  );

  test('délier garde les listes; effacer arrête l’autre appareil', () async {
    await tv.favorites.toggle(_ch(1, 'RDS'));
    await link();
    expect(await phone.sync.leave(everywhere: true), isNull);
    expect(phone.sync.code, isNull);
    expect(phone.key.code, isNull);
    expect(await phone.channels(), ['RDS']);
    await tv.sync.run();
    expect(tv.sync.code, isNull);
    expect(tv.sync.error, contains('effacée'));
    expect(await tv.channels(), ['RDS']);
  });
}
