import 'package:flutter_test/flutter_test.dart';
import 'package:iptv/playback/reserve_policy.dart';
import 'package:iptv/xtream/client.dart';
import 'package:iptv/xtream/models.dart';

import '../tool/fake_xtream_server.dart';

XtreamClient _client(int port, {String password = 'secret'}) => XtreamClient(
  XtreamProfile(
    name: 'Test',
    server: Uri.parse('http://127.0.0.1:$port'),
    username: 'demo',
    password: password,
  ),
);

void main() {
  test('adresse du serveur : formes acceptées et refusées', () {
    String? parse(String s) => XtreamProfile.parseServer(s)?.toString();
    expect(parse('exemple.com'), 'http://exemple.com');
    expect(parse(' exemple.com:8080 '), 'http://exemple.com:8080');
    expect(parse('https://exemple.com:443/'), 'https://exemple.com');
    expect(
      parse('http://exemple.com:80/player_api.php?username=a&password=b'),
      'http://exemple.com',
    );
    expect(
      parse('http://exemple.com:80/get.php?username=a&password=b&type=m3u'),
      'http://exemple.com',
    );
    expect(parse('http://exemple.com/iptv/'), 'http://exemple.com/iptv');
    expect(parse(''), isNull);
    expect(parse('ftp://exemple.com'), isNull);
    expect(parse('http://'), isNull);
  });

  test('compte, catégories et chaînes, malgré les types mélangés', () async {
    final server = await FakeXtreamServer.start();
    addTearDown(server.stop);
    final client = _client(server.port);
    final account = await client.account();
    expect(account.status, 'Active');
    expect(account.maxConnections, 1);
    final categories = await client.liveCategories();
    expect(categories.map((c) => c.id), ['1', '2']);
    final channels = await client.liveChannels();
    expect(channels.map((c) => c.streamId), [101, 102]);
    expect(channels.map((c) => c.categoryId), ['1', '1']);
    expect(channels.first.epgChannelId, 'test.ca');
    expect(channels.last.logo, isNull);
    expect(
      client.liveStreamUri(channels.first).path,
      '/live/demo/secret/101.ts',
    );
  });

  test('les erreurs ne montrent jamais le mot de passe', () async {
    final server = await FakeXtreamServer.start();
    final port = server.port;
    final wrong = _client(port, password: 'mauvais-mdp');
    await expectLater(
      wrong.account(),
      throwsA(
        isA<XtreamException>().having(
          (e) => '$e',
          'message',
          'Utilisateur ou mot de passe refusé.',
        ),
      ),
    );
    await server.stop();
    await expectLater(
      wrong.account(),
      throwsA(
        isA<XtreamException>().having(
          (e) => '$e',
          'message',
          allOf(contains('injoignable'), isNot(contains('mauvais-mdp'))),
        ),
      ),
    );
  });

  test('un mot de passe avec caractères spéciaux reste intact', () {
    final client = XtreamClient(
      XtreamProfile(
        name: '',
        server: Uri.parse('http://exemple.com'),
        username: 'a@b',
        password: 'x/y ?&#é',
      ),
    );
    final uri = client.liveStreamUri(const LiveChannel(streamId: 7, name: ''));
    expect(uri.pathSegments, ['live', 'a@b', 'x/y ?&#é', '7.ts']);
  });

  test('plafond mémoire et vitesse de remplissage', () {
    const mib = 1024 * 1024;
    expect(ReservePolicy.maxBytes(500 * mib), 200 * mib);
    expect(ReservePolicy.maxBytes(4000 * mib), 300 * mib);
    expect(ReservePolicy.maxBytes(50 * mib), 48 * mib);
    const policy = ReservePolicy();
    expect(policy.nextSpeed(reserve: 5, current: 1), 0.95);
    expect(policy.nextSpeed(reserve: 57, current: 0.95), 0.95);
    expect(policy.nextSpeed(reserve: 60, current: 0.95), 1);
    expect(policy.nextSpeed(reserve: 57, current: 1), 1);
  });
}
