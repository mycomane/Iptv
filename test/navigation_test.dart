import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:iptv/main.dart';
import 'package:iptv/profile/profile_store.dart';
import 'package:iptv/ui/live_screen.dart';
import 'package:iptv/xtream/client.dart';
import 'package:iptv/xtream/models.dart';
import 'package:material_ui/material_ui.dart';

class _MemoryStore implements ProfileStore {
  XtreamProfile? saved;

  @override
  Future<XtreamProfile?> load() async => saved;

  @override
  Future<void> save(XtreamProfile profile) async => saved = profile;
}

class _FakeClient extends XtreamClient {
  _FakeClient(super.profile);

  @override
  Future<XtreamAccount> account() async {
    if (profile.password != 'bon') {
      throw const XtreamException('Utilisateur ou mot de passe refusé.');
    }
    return XtreamAccount.fromJson(const {'auth': 1});
  }

  @override
  Future<List<LiveCategory>> liveCategories() async => const [
    LiveCategory(id: '1', name: 'Sports'),
    LiveCategory(id: '2', name: 'Nouvelles'),
  ];

  @override
  Future<List<LiveChannel>> liveChannels(LiveCategory category) async => [
    LiveChannel(streamId: 1, name: '${category.name} A'),
    LiveChannel(streamId: 2, name: '${category.name} B'),
  ];
}

String? _focusedText(WidgetTester tester) {
  final context = FocusManager.instance.primaryFocus?.context;
  if (context == null) return null;
  final texts = find.descendant(
    of: find.byElementPredicate((e) => e == context),
    matching: find.byType(Text),
  );
  return texts.evaluate().isEmpty
      ? null
      : (texts.evaluate().first.widget as Text).data;
}

void main() {
  Future<void> press(WidgetTester tester, LogicalKeyboardKey key) async {
    await tester.sendKeyEvent(key);
    await tester.pumpAndSettle();
  }

  void tvScreen(WidgetTester tester) {
    tester.view.physicalSize = const Size(1920, 1080);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
  }

  testWidgets('la manette parcourt le formulaire de haut en bas', (
    tester,
  ) async {
    tvScreen(tester);
    final store = _MemoryStore();
    await tester.pumpWidget(
      IptvApp(store: store, createClient: _FakeClient.new),
    );
    final fields = find.byType(TextField);
    await tester.showKeyboard(fields.at(0));
    for (final (i, text) in [
      'Maison',
      'exemple.com',
      'moi',
      'mauvais',
    ].indexed) {
      expect(
        tester
            .widget<EditableText>(find.byType(EditableText).at(i))
            .focusNode
            .hasFocus,
        isTrue,
        reason: 'champ $i',
      );
      await tester.enterText(fields.at(i), text);
      await press(tester, LogicalKeyboardKey.arrowDown);
    }
    await press(tester, LogicalKeyboardKey.arrowDown);
    expect(_focusedText(tester), 'Se connecter');
    await press(tester, LogicalKeyboardKey.select);
    expect(find.text('Utilisateur ou mot de passe refusé.'), findsOneWidget);
    expect(store.saved, isNull);

    await tester.enterText(fields.at(3), 'bon');
    await tester.tap(find.text('Se connecter'));
    await tester.pumpAndSettle();
    expect(find.byType(LiveScreen), findsOneWidget);
    expect(store.saved?.server.toString(), 'http://exemple.com');
  });

  final profile = XtreamProfile(
    name: 'Test',
    server: Uri.parse('http://exemple.com'),
    username: 'moi',
    password: 'bon',
  );

  testWidgets('télé : catégorie, puis chaîne, tout à la manette', (
    tester,
  ) async {
    tvScreen(tester);
    await tester.pumpWidget(
      IptvApp(
        store: _MemoryStore(),
        initialProfile: profile,
        createClient: _FakeClient.new,
      ),
    );
    await tester.pumpAndSettle();
    expect(_focusedText(tester), 'Sports');
    await press(tester, LogicalKeyboardKey.arrowDown);
    expect(_focusedText(tester), 'Nouvelles');
    await press(tester, LogicalKeyboardKey.select);
    expect(find.text('Nouvelles A'), findsOneWidget);
    await press(tester, LogicalKeyboardKey.arrowRight);
    expect(_focusedText(tester), startsWith('Nouvelles '));
    await press(tester, LogicalKeyboardKey.arrowLeft);
    expect(_focusedText(tester), 'Nouvelles');
  });

  testWidgets('iPhone : la liste des chaînes remplace les catégories', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1179, 2556);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      IptvApp(
        store: _MemoryStore(),
        initialProfile: profile,
        createClient: _FakeClient.new,
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sports'));
    await tester.pumpAndSettle();
    expect(find.text('Sports A'), findsOneWidget);
    expect(find.text('Nouvelles'), findsNothing);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.text('Nouvelles'), findsOneWidget);
  });
}
