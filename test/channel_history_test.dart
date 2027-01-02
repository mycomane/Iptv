import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:iptv/favorites/channel_history.dart';
import 'package:iptv/xtream/models.dart';

void main() {
  late Directory dir;
  late DateTime now;
  setUp(() {
    dir = Directory.systemTemp.createTempSync('history');
    now = DateTime(2027, 1, 31, 20);
  });
  tearDown(() => dir.deleteSync(recursive: true));

  ChannelHistory open() => ChannelHistory(
    file: () async => File('${dir.path}/channels.json'),
    clock: () => now,
  );
  LiveChannel channel(int id, String name) =>
      LiveChannel(streamId: id, name: name, logo: 'http://logo/$id');
  List<String> names(ChannelHistory history) => [
    for (final w in history.recent()) w.channel.name,
  ];

  test('la dernière regardée d’abord, une seule fois', () async {
    final history = open();
    await history.flush();
    for (final name in ['Sports', 'Nouvelles', 'Films', 'Sports']) {
      now = now.add(const Duration(minutes: 10));
      history.opened(channel(name.length, name));
    }
    expect(names(history), ['Sports', 'Films', 'Nouvelles']);
    expect(history.recent().first.at, now);

    history.forget(channel(5, 'Films'));
    await history.flush();
    final reopened = open();
    await reopened.flush();
    expect(names(reopened), ['Sports', 'Nouvelles']);
    expect(reopened.recent().first.at, now);
    expect(reopened.recent().first.channel.logo, 'http://logo/6');

    for (var i = 0; i < 30; i++) {
      reopened.opened(channel(100 + i, 'Chaîne $i'));
    }
    expect(names(reopened), hasLength(20));
    expect(names(reopened).first, 'Chaîne 29');
    await reopened.flush();
  });

  test('un fichier abîmé ne gêne rien', () async {
    File('${dir.path}/channels.json').writeAsStringSync('{oups');
    final history = open();
    await history.flush();
    expect(history.isEmpty, isTrue);
    history.opened(channel(1, 'Sports'));
    await history.flush();
    expect(names(history), ['Sports']);
  });
}
