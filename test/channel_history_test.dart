import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:iptv/favorites/channel_history.dart';
import 'package:iptv/trends/trend_window.dart';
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

  test('plus regardées par jour, semaine et mois; dernières d’abord', () async {
    final history = open();
    await history.flush();
    void watch(LiveChannel c, DateTime at, int minutes) {
      now = at;
      history.opened(c);
      for (var i = 0; i < minutes; i++) {
        history.watched(c);
      }
    }

    final (sports, news, films) = (
      channel(1, 'Sports'),
      channel(2, 'Nouvelles'),
      channel(3, 'Films'),
    );
    watch(channel(4, 'Trop vieille'), DateTime(2026, 12, 20), 90);
    watch(films, DateTime(2027, 1, 10), 50);
    watch(news, DateTime(2027, 1, 26), 30);
    watch(sports, DateTime(2027, 1, 31, 19), 10);
    watch(channel(5, 'Ouverte par erreur'), DateTime(2027, 1, 31, 20), 0);

    List<String> most(TrendWindow window) {
      history.choose(window);
      return [
        for (final m in history.most())
          '${m.channel.name} ${m.time.inMinutes}',
      ];
    }

    expect(most(TrendWindow.day), ['Sports 10']);
    expect(most(TrendWindow.week), ['Nouvelles 30', 'Sports 10']);
    expect(most(TrendWindow.month), ['Films 50', 'Nouvelles 30', 'Sports 10']);
    expect(history.recent().map((r) => r.channel.name), [
      'Ouverte par erreur',
      'Sports',
      'Nouvelles',
      'Films',
      'Trop vieille',
    ]);

    history.forget(films);
    await history.flush();
    final reopened = open();
    await reopened.flush();
    reopened.choose(TrendWindow.month);
    expect(reopened.most().map((m) => m.channel.name), ['Nouvelles', 'Sports']);
    expect(reopened.most().first.channel.logo, 'http://logo/2');
    expect(reopened.recent(), hasLength(4));
  });

  test('un fichier abîmé ne gêne rien', () async {
    File('${dir.path}/channels.json').writeAsStringSync('{oups');
    final history = open();
    await history.flush();
    expect(history.isEmpty, isTrue);
    history.watched(channel(1, 'Sports'));
    await history.flush();
    expect(history.most(), hasLength(1));
  });
}
