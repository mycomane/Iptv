import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:iptv/update/updates.dart';
import 'package:iptv/version.dart';

void main() {
  final apk = List.generate(3 << 20, (i) => i % 251);
  final commit = 'c' * 40;
  late Directory dir;
  late String version;
  late List<int> served;
  late List<String> asked;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('updates');
    version = '99.0.0';
    served = apk;
    asked = [];
  });
  tearDown(() => dir.deleteSync(recursive: true));

  Updates open({bool supported = true, String? processor}) => Updates(
    supported: supported,
    processor: () async => processor,
    folder: () async => dir,
    httpClient: MockClient((request) async {
      asked.add(request.url.path);
      return request.url.path.endsWith('.json')
          ? http.Response(
              jsonEncode({
                'version': version,
                'commit': commit,
                'sha256': '${sha256.convert(apk)}',
                'files': {'arm64-v8a': '${sha256.convert(apk)}'},
                'notes': 'Du neuf',
              }),
              200,
            )
          : http.Response.bytes(served, 200);
    }),
  );

  test('compare les versions', () {
    expect(Updates.isNewer('0.10.0', '0.9.3'), isTrue);
    expect(Updates.isNewer('0.9.0', '0.9.0'), isFalse);
    expect(Updates.isNewer('0.8.9', '0.9.0'), isFalse);
    expect(Updates.isNewer('1.0', '0.9.9'), isTrue);
  });

  test('annonce, télécharge le bon commit, ne reprend pas deux fois', () async {
    final updates = open();
    await updates.checkIfOld();
    await updates.checkIfOld();
    expect(asked, ['/mycomane/Iptv/tv/version.json']);
    final release = updates.available!;
    expect(release.notes, 'Du neuf');
    expect(await updates.download(release).last, 1);
    expect(asked.last, '/mycomane/Iptv/$commit/tv.apk');
    final file = File('${dir.path}/updates/lecteur-99.0.0.apk');
    expect(file.lengthSync(), apk.length);
    final before = asked.length;
    expect(await updates.download(release).last, 1);
    expect(asked, hasLength(before));
    updates.dispose();

    // Une fois installée, son fichier part, même sans réponse de GitHub. Celui
    // d'une version à installer reste.
    final old = [
      for (final name in ['lecteur.apk', 'lecteur-$appVersion.apk'])
        File('${dir.path}/updates/$name')..writeAsBytesSync([1]),
    ];
    version = 'illisible';
    final after = open();
    await after.checkIfOld();
    expect(after.available, isNull);
    expect(old.any((f) => f.existsSync()), isFalse);
    expect(file.existsSync(), isTrue);
    after.dispose();
  });

  test('prend le fichier du processeur, s’il y en a un', () async {
    final updates = open(processor: 'arm64-v8a');
    await updates.checkIfOld();
    expect(await updates.download(updates.available!).last, 1);
    expect(asked.last, '/mycomane/Iptv/$commit/tv-arm64-v8a.apk');
    updates.dispose();
    final other = open(processor: 'armeabi-v7a');
    await other.checkIfOld();
    expect(other.available!.file, 'tv.apk');
    other.dispose();
  });

  test('fichier abîmé refusé; rien sur iPhone', () async {
    final updates = open();
    await updates.checkIfOld();
    served = [1, 2, 3];
    await expectLater(
      updates.download(updates.available!).drain<void>(),
      throwsA(isA<UpdateException>()),
    );
    updates.dispose();
    final phone = open(supported: false);
    asked.clear();
    await phone.checkIfOld();
    expect(asked, isEmpty);
    phone.dispose();
  });
}
