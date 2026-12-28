import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' show DatabaseConnection;
import 'package:drift/native.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:iptv/account/account.dart';
import 'package:iptv/account/account_server.dart';
import 'package:iptv/favorites/now_playing.dart';
import 'package:iptv/lang.dart';
import 'package:iptv/shop/license.dart';
import 'package:iptv/shop/shop.dart';
import 'package:iptv/shop/storefront.dart';
import 'package:iptv/shop/trial_server.dart';
import 'package:iptv/sync/sync.dart';
import 'package:iptv/sync/sync_code.dart';
import 'package:iptv/sync/sync_server.dart';
import 'package:iptv/favorites/library_database.dart';
import 'package:iptv/team/team.dart';
import 'package:iptv/ui/account_screen.dart';
import 'package:iptv/ui/hockey_card.dart';
import 'package:iptv/ui/shop_screen.dart';
import 'package:iptv/ui/touch.dart';
import 'package:iptv/xtream/client.dart';
import 'package:iptv/xtream/models.dart';
import 'package:iptv/xtream/program.dart';
import 'package:material_ui/material_ui.dart';

class _Memory implements LicenseMemory {
  String? text;

  @override
  Future<String?> load() async => text;
  @override
  Future<void> save(String text) async => this.text = text;
}

class _AccountMemory implements AccountMemory {
  String? text;

  @override
  Future<String?> load() async => text;
  @override
  Future<void> save(String? text) async => this.text = text;
}

class _FakeShop implements Shop {
  _FakeShop({this.sellsTrial = true, required this.clock});

  final DateTime Function() clock;
  bool owned = false;
  bool down = false;
  bool cancels = false;
  DateTime? trial;

  /// Comptes qui ont acheté ailleurs.
  final accounts = <String>{};
  String? account;

  @override
  final bool sellsTrial;

  Bought _answer() {
    if (down) throw const ShopException('Magasin injoignable.');
    return (owned: owned || accounts.contains(account), trialStart: trial);
  }

  @override
  Future<String?> price() async => down ? null : r'19,99 $';
  @override
  Future<Bought> bought() async => _answer();
  @override
  Future<Bought?> buy() async {
    if (cancels) return null;
    _answer();
    owned = true;
    return _answer();
  }

  @override
  Future<Bought?> startTrial() async {
    if (cancels) return null;
    trial ??= clock();
    return _answer();
  }

  @override
  Future<Bought> restore() async => _answer();
  @override
  Future<Bought> identify(String? account) async {
    this.account = account;
    return _answer();
  }
}

void main() {
  var now = DateTime(2026, 12, 28, 12);
  setUp(() => now = DateTime(2026, 12, 28, 12));

  License open(Shop shop, _Memory memory, {TrialServer? trials}) =>
      License(shop: shop, memory: memory, trials: trials, clock: () => now);

  test('essai de 7 jours, puis achat', () async {
    final shop = _FakeShop(clock: () => now);
    final license = open(shop, _Memory());
    await license.start();
    expect(license.state, LicenseState.fresh);
    expect(license.canWatch, isFalse);
    expect(await license.startTrial(), isNull);
    expect(license.state, LicenseState.trial);
    expect(license.daysLeft, 7);
    now = now.add(const Duration(days: 6, hours: 1));
    expect(license.daysLeft, 1);
    expect(license.canWatch, isTrue);
    now = now.add(const Duration(days: 1));
    expect(license.state, LicenseState.expired);
    expect(license.canWatch, isFalse);
    shop.cancels = true;
    expect(await license.buy(), isNull);
    expect(license.state, LicenseState.expired);
    shop.cancels = false;
    expect(await license.buy(), isNull);
    expect(license.state, LicenseState.owned);
  });

  test('sans réseau, garde ce qu’il sait; un remboursement referme', () async {
    final shop = _FakeShop(clock: () => now)..owned = true;
    final memory = _Memory();
    await open(shop, memory).start();
    shop.down = true;
    final license = open(shop, memory);
    await license.start();
    expect(license.state, LicenseState.owned);
    shop
      ..down = false
      ..owned = false;
    expect(await license.refresh(), isNull);
    expect(license.state, LicenseState.fresh);
  });

  test('reculer l’horloge ne rallonge pas l’essai', () async {
    final shop = _FakeShop(clock: () => now);
    final memory = _Memory();
    await open(shop, memory).startTrial();
    now = now.add(const Duration(days: 8));
    await open(shop, memory).start();
    now = now.subtract(const Duration(days: 7));
    final license = open(shop, memory);
    await license.start();
    expect(license.state, LicenseState.expired);
  });

  test('Android : l’essai survit à une réinstallation', () async {
    DateTime? began;
    final asked = <Map<String, dynamic>>[];
    final trials = TrialServer(
      device: () async => 'appareil',
      server: SyncServer(
        httpClient: MockClient((request) async {
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          asked.add(body);
          if (body['p_commencer'] == true) began ??= now;
          return http.Response('${began?.millisecondsSinceEpoch}', 200);
        }),
      ),
    );
    final shop = _FakeShop(sellsTrial: false, clock: () => now);
    var license = open(shop, _Memory(), trials: trials);
    await license.start();
    expect(license.state, LicenseState.fresh);
    await license.startTrial();
    expect(license.state, LicenseState.trial);
    now = now.add(const Duration(days: 3));
    license = open(shop, _Memory(), trials: trials);
    await license.start();
    expect(license.daysLeft, 4);
    expect(asked.first['p_appareil'], matches(r'^[0-9a-f]{64}$'));
  });

  /// Supabase, en petit : un code par courriel, une session qui se renouvelle.
  http.Client supabase({required String id, String? code}) {
    var session = 0;
    var gone = false;
    String? kept = code;
    return MockClient((request) async {
      final body = request.body.isEmpty ? null : jsonDecode(request.body);
      http.Response sessionOf() => http.Response(
        jsonEncode({
          'access_token': 'acces$session',
          'refresh_token': 'suite${++session}',
          'user': {'id': id, 'email': 'moi@exemple.com'},
        }),
        200,
      );
      switch (request.url.path.split('/').last) {
        case 'otp':
          return http.Response('{}', 200);
        case 'verify':
          return body['token'] == '123456'
              ? sessionOf()
              : http.Response('{"error_code":"otp_expired"}', 403);
        case 'token':
          return !gone && body['refresh_token'] == 'suite$session'
              ? sessionOf()
              : http.Response('{}', 400);
        case 'trivue_compte':
          expect(request.headers['Authorization'], startsWith('Bearer acces'));
          return http.Response(jsonEncode(kept ??= body['p_code']), 200);
        case 'trivue_supprimer_compte':
          gone = true;
          return http.Response('', 204);
        default:
          return http.Response('{}', 204);
      }
    });
  }

  test('compte : un achat fait ailleurs ouvre cet appareil', () async {
    final shop = _FakeShop(clock: () => now)..accounts.add('u1');
    final memory = _AccountMemory();
    final code = SyncCode.create().text;
    final client = supabase(id: 'u1', code: code);
    Storefront store() => Storefront(
      license: open(shop, _Memory()),
      account: Account(
        server: AccountServer(httpClient: client),
        memory: memory,
      ),
    );
    var front = store();
    await front.start();
    expect(front.license.canWatch, isFalse);
    expect(await front.account.sendCode('pas une adresse'), isNotNull);
    expect(await front.account.sendCode('moi@exemple.com'), isNull);
    expect(await front.account.signIn('moi@exemple.com', '999999'), isNotNull);
    expect(await front.account.signIn('moi@exemple.com', '123 456'), isNull);
    expect(front.license.state, LicenseState.owned);
    // La session se renouvelle, et le code de synchro du compte l'emporte.
    expect(await front.account.syncCode(null), code);
    expect(await front.account.syncCode(null), code);
    front = store();
    await front.start();
    expect(front.account.email, 'moi@exemple.com');
    expect(front.license.state, LicenseState.owned);
    expect(await front.account.erase(), isNull);
    expect(front.account.id, isNull);
    expect(memory.text, isNull);
    expect(front.license.canWatch, isFalse);
  });

  testWidgets('la lecture demande l’essai, puis s’ouvre', (tester) async {
    final shop = _FakeShop(clock: () => now)..cancels = true;
    final store = Storefront(
      license: open(shop, _Memory()),
      account: Account(
        server: AccountServer(httpClient: supabase(id: 'u1')),
        memory: _AccountMemory(),
      ),
    );
    await store.start();
    bool? may;
    await tester.pumpWidget(
      StorefrontScope(
        storefront: store,
        child: MaterialApp(
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () async => may = await mayWatch(context),
              child: const Text('Regarder'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Regarder'));
    await tester.pumpAndSettle();
    expect(find.textContaining(r'19,99 $, une seule fois'), findsOneWidget);
    // Il renonce dans la feuille du magasin : l'écran reste.
    await tester.sendKeyEvent(LogicalKeyboardKey.select);
    await tester.pumpAndSettle();
    expect(find.byType(ShopScreen), findsOneWidget);
    shop.cancels = false;
    await tester.tap(find.text('Commencer mes 7 jours'));
    await tester.pumpAndSettle();
    expect(find.byType(ShopScreen), findsNothing);
    expect(may, isTrue);
    now = now.add(const Duration(days: 8));
    await tester.tap(find.text('Regarder'));
    await tester.pumpAndSettle();
    expect(find.text('Ton essai est terminé'), findsOneWidget);
    await tester.tap(find.text('Restaurer mes achats'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Aucun achat'), findsOneWidget);
  });

  testWidgets('anglais : prix, essai et heures', (tester) async {
    englishForTests = true;
    addTearDown(() => englishForTests = null);
    final shop = _FakeShop(clock: () => now);
    final store = Storefront(
      license: open(shop, _Memory()),
      account: Account(
        server: AccountServer(httpClient: supabase(id: 'u1')),
        memory: _AccountMemory(),
      ),
    );
    await store.start();
    await tester.pumpWidget(MaterialApp(home: ShopScreen(storefront: store)));
    await tester.pumpAndSettle();
    for (final text in tester.widgetList<Text>(find.byType(Text))) {
      expect(text.data, isNot(matches(r'[éèêàç]| (le|la|les|un|une|pas) ')));
    }
    expect(find.text('Start my 7 days'), findsOneWidget);
    final late = DateTime(2026, 12, 28, 19, 30);
    expect(whenStarts(late, now), 'Tonight at 7:30 PM');
    expect(
      whenStarts(DateTime(2027, 1, 1, 0, 5), now),
      'Friday, January 1 at 12:05 AM',
    );
    englishForTests = null;
    expect(whenStarts(late, now), 'Ce soir à 19 h 30');
    expect(
      whenStarts(DateTime(2027, 1, 1, 14), now),
      'Vendredi 1er janvier à 14 h',
    );
  });

  testWidgets('télé : le compte se fait à la manette', (tester) async {
    final store = Storefront(
      license: open(_FakeShop(clock: () => now), _Memory()),
      account: Account(
        server: AccountServer(httpClient: supabase(id: 'u1')),
        memory: _AccountMemory(),
      ),
    );
    await tester.pumpWidget(
      MaterialApp(home: AccountScreen(storefront: store)),
    );
    await tester.enterText(
      find.byKey(const ValueKey('courriel')),
      'moi@exemple.com',
    );
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('code')), '123456');
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.sendKeyEvent(LogicalKeyboardKey.select);
    await tester.pumpAndSettle();
    expect(find.text('Connecté : moi@exemple.com'), findsOneWidget);
    await tester.tap(find.text('Effacer mon compte'));
    await tester.pumpAndSettle();
    expect(store.account.id, isNotNull);
    await tester.tap(find.text('Oui, effacer mon compte'));
    await tester.pumpAndSettle();
    expect(store.account.id, isNull);
  });

  test('synchro : un appareil adopte le code du compte', () async {
    final db = LibraryDatabase(DatabaseConnection(NativeDatabase.memory()));
    final created = <Object?>[];
    final sync = Sync(
      db,
      Uri.parse('http://exemple.com'),
      store: _SyncKey(),
      server: SyncServer(
        httpClient: MockClient((request) async {
          created.add(jsonDecode(request.body)['p_create']);
          return http.Response('{"notes":[],"more":false,"seq":0}', 200);
        }),
      ),
    );
    final code = SyncCode.create().text;
    expect(await sync.adopt(code), isNull);
    expect(sync.code, code);
    expect(created.first, isTrue);
    final calls = created.length;
    expect(await sync.adopt(code), isNull);
    expect(created, hasLength(calls));
    sync.dispose();
    await db.close();
  });

  test('équipe : son match est cherché dans le guide', () async {
    final folder = await Directory.systemTemp.createTemp('equipe');
    final team = Team(file: () async => File('${folder.path}/equipe.txt'));
    await team.choose('Étoiles Bleues');
    expect(team.isIn('Hockey : Faucons - ÉTOILES BLEUES (direct)'), isTrue);
    expect(team.isIn('Étoiles filantes'), isFalse);
    final playing = NowPlaying(_Guide(() => now), clock: () => now, ahead: 30);
    await playing.refresh([1, 2], () => true);
    expect(playing.next(team.isIn)?.streamId, 2);
    final again = Team(file: () async => File('${folder.path}/equipe.txt'));
    await again.load();
    expect(again.name, 'Étoiles Bleues');
    await again.choose(' ');
    expect(again.isIn('Étoiles Bleues'), isFalse);
    await folder.delete(recursive: true);
  });

  testWidgets('téléphone Android : l’appareil dit s’il se touche', (
    tester,
  ) async {
    addTearDown(() => androidTouch = false);
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('iptv/device'),
      (call) async => call.method == 'touch' ? true : null,
    );
    expect(touchOnly, isFalse);
    await findTouch();
    expect(touchOnly, isTrue);
  });
}

class _SyncKey implements SyncKey {
  @override
  Future<String?> load() async => null;
  @override
  Future<void> save(String? code) async {}
}

class _Guide extends XtreamClient {
  _Guide(this._clock)
    : super(
        XtreamProfile(
          name: 'Test',
          server: Uri.parse('http://exemple.com'),
          username: 'moi',
          password: 'bon',
        ),
      );

  final DateTime Function() _clock;

  @override
  Future<List<Program>> shortGuide(int streamId, {int limit = 6}) async => [
    for (var i = 0; i < 4; i++)
      Program(
        title: i == 4 - streamId ? 'Étoiles bleues – Faucons' : 'Nouvelles',
        start: _clock().add(Duration(hours: i)),
        end: _clock().add(Duration(hours: i + 1)),
      ),
  ];
}
