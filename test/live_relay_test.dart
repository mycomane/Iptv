import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:iptv/playback/live_relay.dart';
import 'package:iptv/playback/relay.dart';

import '../tool/fake_xtream_server.dart';

void main() {
  late FakeXtreamServer server;
  late LiveRelay relay;
  late List<(RelayStatus, int?)> statuses;

  setUp(() async {
    server = await FakeXtreamServer.start(
      ts: Uint8List(188 * 1000)..fillRange(0, 188 * 1000, 0x47),
      bytesPerSecond: 188 * 100,
    );
    statuses = [];
    relay = await LiveRelay.start(
      Uri.parse('http://127.0.0.1:${server.port}/live/demo/secret/1.ts'),
      onStatus: (status, code) => statuses.add((status, code)),
    );
  });

  tearDown(() async {
    await relay.close();
    await server.stop();
  });

  Future<StreamSubscription<List<int>>> connect(void Function(int) got) async {
    final client = HttpClient();
    addTearDown(() => client.close(force: true));
    final response = await (await client.getUrl(relay.uri)).close();
    return response.listen((c) => got(c.length), onError: (_) {});
  }

  test(
    'recolle le flux après une coupure, sans doubler la connexion',
    () async {
      var bytes = 0;
      await connect((n) => bytes += n);
      await Future<void>.delayed(const Duration(seconds: 1));
      expect(bytes, greaterThan(0));
      server.outage('close', 2);
      await Future<void>.delayed(const Duration(milliseconds: 1800));
      final during = bytes;
      await Future<void>.delayed(const Duration(seconds: 3));
      expect(bytes, greaterThan(during));
      expect(server.peakLive, 1);
      expect(relay.reconnections, greaterThan(0));
      expect(statuses, contains((RelayStatus.interrupted, null)));
    },
  );

  test('signale un refus avec son code, puis réessaie', () async {
    server.outage('refuse', 2);
    var bytes = 0;
    await connect((n) => bytes += n);
    await Future<void>.delayed(const Duration(milliseconds: 500));
    expect(statuses.last, (RelayStatus.refused, 403));
    await Future<void>.delayed(const Duration(seconds: 4));
    expect(bytes, greaterThan(0));
  });

  test('fermer coupe la connexion au fournisseur', () async {
    await connect((_) {});
    await Future<void>.delayed(const Duration(milliseconds: 500));
    expect(server.openLive, 1);
    await relay.close();
    await Future<void>.delayed(const Duration(milliseconds: 500));
    expect(server.openLive, 0);
  });

  test('refuse un chemin inconnu', () async {
    final client = HttpClient();
    addTearDown(() => client.close(force: true));
    final request = await client.getUrl(relay.uri.replace(path: '/autre.ts'));
    expect((await request.close()).statusCode, 404);
    expect(server.requests, isEmpty);
  });
}
