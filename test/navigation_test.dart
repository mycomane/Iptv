import 'dart:async';
import 'dart:io';

import 'package:drift/drift.dart' show DatabaseConnection, Value;
import 'package:drift/native.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:iptv/ui/film_screen.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:iptv/catalog/catalog.dart';
import 'package:iptv/catalog/database.dart';
import 'package:iptv/favorites/channel_history.dart';
import 'package:iptv/favorites/library_database.dart';
import 'package:iptv/hockey/hockey.dart';
import 'package:iptv/lang.dart';
import 'package:iptv/main.dart';
import 'package:iptv/playback/playback_session.dart';
import 'package:iptv/profile/profile_store.dart';
import 'package:iptv/sync/sync.dart';
import 'package:iptv/sync/sync_server.dart';
import 'package:iptv/trends/trends.dart';
import 'package:iptv/ui/movie_screen.dart';
import 'package:iptv/ui/player_button.dart';
import 'package:iptv/ui/player_frame.dart';
import 'package:iptv/ui/title_actions.dart';
import 'package:iptv/ui/touch.dart';
import 'package:iptv/update/updates.dart';
import 'package:iptv/ui/home_screen.dart';
import 'package:iptv/ui/opening.dart';
import 'package:iptv/ui/profile_screen.dart';
import 'package:iptv/version.dart';
import 'package:iptv/vod/models.dart';
import 'package:iptv/vod/watching.dart';
import 'package:iptv/xtream/client.dart';
import 'package:iptv/xtream/models.dart';
import 'package:iptv/xtream/program.dart';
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
  Future<List<LiveChannel>> liveChannels() async {
    if (offline) throw const XtreamException('Serveur injoignable.');
    return const [
      LiveChannel(streamId: 1, name: 'Sports A', categoryId: '1'),
      LiveChannel(streamId: 2, name: 'Sports B', categoryId: '1'),
      LiveChannel(streamId: 3, name: 'Nouvelles A', categoryId: '2'),
      LiveChannel(streamId: 4, name: 'Nouvelles B', categoryId: '2'),
    ];
  }

  static bool offline = false;

  @override
  Future<List<Program>> shortGuide(int streamId, {int limit = 6}) async => [
    Program(
      title: 'Émission $streamId',
      start: DateTime.now().subtract(const Duration(minutes: 5)),
      end: DateTime.now().add(const Duration(hours: 1)),
    ),
  ];

  @override
  Future<List<LiveCategory>> titleCategories(TitleKind kind) async => const [
    LiveCategory(id: '5', name: 'Drames'),
    LiveCategory(id: '6', name: 'Comédies'),
  ];

  @override
  Future<List<VodTitle>> titles(TitleKind kind) async => [
    for (var i = 0; i < 40; i++)
      VodTitle(
        kind: kind,
        id: i,
        name: 'Titre $i',
        categoryId: i < 30 ? '5' : '6',
        added: 100 - i,
      ),
  ];

  @override
  Future<TitleInfo> movieInfo(int id) async =>
      const TitleInfo(duration: Duration(seconds: 172));

  @override
  Future<Object?> seriesSheet(int id) async => {
    'episodes': {
      for (final season in ['1', '2'])
        season: [
          for (var i = 1; i < 4; i++)
            {'id': i, 'episode_num': i, 'title': 'Épisode $season-$i'},
        ],
    },
  };
}

class _SyncKey implements SyncKey {
  @override
  Future<String?> load() async => null;
  @override
  Future<void> save(String? code) async {}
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
  late Catalog catalog;
  late LibraryDatabase library;
  setUp(() {
    _FakeClient.offline = false;
    DatabaseConnection memory() => DatabaseConnection(
      NativeDatabase.memory(),
      closeStreamsSynchronously: true,
    );
    catalog = Catalog(CatalogDatabase(memory()));
    library = LibraryDatabase(memory());
  });
  tearDown(() async {
    await catalog.close();
    await library.close();
  });

  Future<void> press(WidgetTester tester, LogicalKeyboardKey key) async {
    await tester.sendKeyEvent(key);
    await tester.pumpAndSettle();
  }

  Future<void> openSettings(WidgetTester tester) async {
    await tester.tap(find.byIcon(Icons.settings));
    await tester.pumpAndSettle();
  }

  void tvScreen(WidgetTester tester) {
    tester.view.physicalSize = const Size(1920, 1080);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
  }

  testWidgets('le film finit pendant un choix : tout se ferme', (tester) async {
    late BuildContext film;
    await tester.pumpWidget(const MaterialApp(home: Text('fiche')));
    final navigator = tester.state<NavigatorState>(find.byType(Navigator));
    unawaited(
      navigator.push(
        MaterialPageRoute<void>(
          builder: (context) {
            film = context;
            return const Text('film');
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
    unawaited(
      showDialog<void>(context: film, builder: (_) => const Text('télés')),
    );
    await tester.pumpAndSettle();
    leaveScreen(film);
    // Déjà en train de partir : la fiche reste.
    leaveScreen(film);
    await tester.pumpAndSettle();
    expect(find.text('fiche'), findsOneWidget);
    expect(find.text('film'), findsNothing);
    expect(find.text('télés'), findsNothing);
  });

  testWidgets('la manette parcourt le formulaire de haut en bas', (
    tester,
  ) async {
    tvScreen(tester);
    final store = _MemoryStore();
    await tester.pumpWidget(
      IptvApp(
        store: store,
        catalog: catalog,
        library: library,
        createClient: _FakeClient.new,
      ),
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
    expect(find.byType(HomeScreen), findsOneWidget);
    expect(store.saved?.server.toString(), 'http://exemple.com');
  });

  testWidgets('la langue change sans relancer l’appli', (tester) async {
    englishForTests = false;
    addTearDown(() => englishForTests = null);
    await tester.pumpWidget(
      IptvApp(
        store: _MemoryStore(),
        catalog: catalog,
        library: library,
        createClient: _FakeClient.new,
      ),
    );
    expect(find.text('Se connecter'), findsOneWidget);
    englishForTests = true;
    tester.platformDispatcher.localesTestValue = const [Locale('en', 'CA')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    await tester.pumpAndSettle();
    expect(find.text('Se connecter'), findsNothing);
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
        catalog: catalog,
        library: library,
        initialProfile: profile,
        createClient: _FakeClient.new,
      ),
    );
    await tester.pumpAndSettle();
    expect(_focusedText(tester), 'Chaînes');
    await press(tester, LogicalKeyboardKey.select);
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

  testWidgets('télé : un code pour relier l’iPhone, tout à la manette', (
    tester,
  ) async {
    tvScreen(tester);
    var down = true;
    await tester.pumpWidget(
      IptvApp(
        store: _MemoryStore(),
        catalog: catalog,
        library: library,
        initialProfile: profile,
        createClient: _FakeClient.new,
        createSync: (library, server) => Sync(
          library,
          server,
          store: _SyncKey(),
          server: SyncServer(
            httpClient: MockClient((request) async {
              if (down) throw const SocketException('coupé');
              return http.Response('{"notes":[],"more":false,"seq":0}', 200);
            }),
            url: 'http://synchro.example',
            key: 'cle',
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await openSettings(tester);
    await tester.tap(find.byIcon(Icons.devices));
    await tester.pumpAndSettle();
    expect(_focusedText(tester), 'Créer un code');
    await press(tester, LogicalKeyboardKey.select);
    expect(find.textContaining('injoignable'), findsOneWidget);
    down = false;
    await press(tester, LogicalKeyboardKey.arrowDown);
    await press(tester, LogicalKeyboardKey.arrowUp);
    await press(tester, LogicalKeyboardKey.select);
    expect(find.textContaining('injoignable'), findsNothing);
    expect(find.textContaining(RegExp(r'^(\w{4}-){4}\w{4}$')), findsOneWidget);
    expect(_focusedText(tester), 'Terminé');
    await press(tester, LogicalKeyboardKey.select);
    expect(find.byIcon(Icons.devices), findsOneWidget);
    // Ferme l'accueil : aucune minuterie ne doit rester.
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
  });

  testWidgets(
    'téléphone : la liste des chaînes remplace les catégories',
    (tester) async {
      androidTouch = true;
      addTearDown(() => androidTouch = false);
      tester.view.physicalSize = const Size(1179, 2556);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        IptvApp(
          store: _MemoryStore(),
          catalog: catalog,
          library: library,
          initialProfile: profile,
          createClient: _FakeClient.new,
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Chaînes'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Sports'));
      await tester.pumpAndSettle();
      expect(find.text('Sports A'), findsOneWidget);
      expect(find.text('Nouvelles'), findsNothing);
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(find.text('Nouvelles'), findsOneWidget);
      // Sans bouton « Retour », une flèche ramène à l'accueil.
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(find.text('Chaînes'), findsOneWidget);
    },
    variant: const TargetPlatformVariant({
      TargetPlatform.iOS,
      TargetPlatform.android,
    }),
  );

  testWidgets(
    'téléphone : les chaînes regardées passent avant les catégories',
    (tester) async {
      androidTouch = true;
      addTearDown(() => androidTouch = false);
      tester.view
        ..physicalSize = const Size(393, 852)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      addTearDown(ChannelHistory.instance.clear);
      ChannelHistory.instance
        ..watched(const LiveChannel(streamId: 2, name: 'Sports B'))
        ..opened(const LiveChannel(streamId: 3, name: 'Nouvelles A'));
      await tester.pumpWidget(
        IptvApp(
          store: _MemoryStore(),
          catalog: catalog,
          library: library,
          initialProfile: profile,
          createClient: _FakeClient.new,
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Chaînes'));
      await tester.pumpAndSettle();
      double top(String text) => tester.getTopLeft(find.text(text)).dy;
      expect(top('Tes plus regardées'), lessThan(top('Continuer à regarder')));
      expect(top('Continuer à regarder'), lessThan(top('Catégories')));
      // Une minute de Sports B; Nouvelles A s'est seulement ouverte.
      expect(find.text('1 min'), findsOneWidget);
      expect(find.text('Sports B'), findsNWidgets(2));
      expect(find.text('Nouvelles A'), findsOneWidget);
      await tester.tap(find.text('Sports'));
      await tester.pumpAndSettle();
      expect(find.text('Sports A'), findsOneWidget);
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(find.text('Tes plus regardées'), findsOneWidget);
    },
  );

  testWidgets('téléphone : une seule icône, et la connexion dans Paramètres', (
    tester,
  ) async {
    androidTouch = true;
    addTearDown(() => androidTouch = false);
    tester.view
      ..physicalSize = const Size(393, 852)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      IptvApp(
        store: _MemoryStore(),
        catalog: catalog,
        library: library,
        initialProfile: profile,
        createClient: _FakeClient.new,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(IconButton), findsOneWidget);
    await openSettings(tester);
    for (final label in ['Tendances', 'Journal des gels', 'Connexion']) {
      expect(find.text(label), findsOneWidget);
    }
    expect(find.textContaining('mot de passe'), findsOneWidget);
    await tester.tap(find.text('Connexion'));
    await tester.pumpAndSettle();
    expect(find.byType(ProfileScreen), findsOneWidget);
  });

  testWidgets(
    'iPhone : le lecteur tourne avec le téléphone, une flèche pour sortir',
    (tester) async {
      tester.view.physicalSize = const Size(1179, 2556);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      final asked = <Object?>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'SystemChrome.setPreferredOrientations') {
            asked.add(call.arguments);
          }
          return null;
        },
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => PlayerFrame(
                    session: null,
                    subject: 'La chaîne',
                    failed: false,
                    paused: false,
                    onTogglePause: () {},
                    info: (_) => const SizedBox.shrink(),
                    actions: const [],
                    output: VideoOutput.standard,
                    onToggleOutput: () {},
                  ),
                ),
              ),
              child: const Text('Ouvrir'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Ouvrir'));
      await tester.pumpAndSettle();
      expect(asked.single, hasLength(3));
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(find.text('Ouvrir'), findsOneWidget);
      expect(asked.last, ['DeviceOrientation.portraitUp']);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );

  testWidgets('bouton du lecteur : dit son nom quand la manette est dessus', (
    tester,
  ) async {
    final focus = FocusNode();
    addTearDown(focus.dispose);
    var pressed = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Center(
          child: PlayerButton(
            icon: Icons.skip_next,
            label: 'Épisode suivant',
            focusNode: focus,
            onPressed: () => pressed++,
          ),
        ),
      ),
    );
    expect(find.text('Épisode suivant'), findsNothing);
    focus.requestFocus();
    await tester.pumpAndSettle();
    expect(find.text('Épisode suivant'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.select);
    expect(pressed, 1);
  });

  test('titre dans le lecteur : sans version, année ni pays', () {
    expect(plainName('EN - Le Départ (2026) (US)'), 'Le Départ');
    expect(plainName('1917 (2019)'), '1917');
    expect(plainName('(2019)'), '(2019)');
  });

  testWidgets('télé : recherche à la manette, sans accent ni pays', (
    tester,
  ) async {
    tvScreen(tester);
    await tester.pumpWidget(
      IptvApp(
        store: _MemoryStore(),
        catalog: catalog,
        library: library,
        initialProfile: profile,
        createClient: _FakeClient.new,
      ),
    );
    await tester.pumpAndSettle();
    await openSettings(tester);
    await tester.tap(find.byIcon(Icons.search));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'nouv');
    await tester.pumpAndSettle();
    expect(find.text('Nouvelles A'), findsOneWidget);
    expect(find.text('Sports A'), findsNothing);
    await press(tester, LogicalKeyboardKey.arrowDown);
    expect(_focusedText(tester), 'Nouvelles A');
    await tester.enterText(find.byType(TextField), 'xyz');
    await tester.pumpAndSettle();
    expect(find.text('Rien pour « xyz ».'), findsOneWidget);
  });

  testWidgets('serveur en panne : la copie locale reste utilisable', (
    tester,
  ) async {
    tvScreen(tester);
    _FakeClient.offline = true;
    await catalog.replace(
      const [LiveCategory(id: '1', name: 'Films')],
      const [LiveChannel(streamId: 9, name: 'Ciné', categoryId: '1')],
      DateTime.now().subtract(const Duration(days: 2)),
    );
    await tester.pumpWidget(
      IptvApp(
        store: _MemoryStore(),
        catalog: catalog,
        library: library,
        initialProfile: profile,
        createClient: _FakeClient.new,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Ancienne liste. Serveur injoignable.'), findsOneWidget);
    await press(tester, LogicalKeyboardKey.select);
    expect(_focusedText(tester), 'Films');
  });

  testWidgets('favoris : appui long, ordre, ouverture directe', (tester) async {
    tvScreen(tester);
    Future<void> open() async {
      await tester.pumpWidget(
        IptvApp(
          key: UniqueKey(),
          store: _MemoryStore(),
          catalog: catalog,
          library: library,
          initialProfile: profile,
          createClient: _FakeClient.new,
        ),
      );
      await tester.pumpAndSettle();
    }

    Future<void> hold(LogicalKeyboardKey key) async {
      await tester.sendKeyDownEvent(key);
      for (var i = 0; i < 5; i++) {
        await tester.sendKeyRepeatEvent(key);
        await tester.pump(const Duration(milliseconds: 50));
      }
      await tester.sendKeyUpEvent(key);
      await tester.pumpAndSettle();
    }

    await open();
    await press(tester, LogicalKeyboardKey.select);
    await press(tester, LogicalKeyboardKey.select);
    await press(tester, LogicalKeyboardKey.arrowRight);
    expect(_focusedText(tester), 'Sports A');
    await hold(LogicalKeyboardKey.select);
    expect(find.text('Sports A ajoutée à Ma liste.'), findsOneWidget);
    await press(tester, LogicalKeyboardKey.arrowDown);
    await hold(LogicalKeyboardKey.select);
    expect(find.byIcon(Icons.check), findsNWidgets(2));

    await open();
    expect(find.text('Sports B'), findsOneWidget);
    await press(tester, LogicalKeyboardKey.arrowDown);
    expect(_focusedText(tester), 'Sports A');
    expect(find.text('Émission 1'), findsOneWidget);
    await press(tester, LogicalKeyboardKey.arrowRight);
    await hold(LogicalKeyboardKey.select);
    expect(_focusedText(tester), 'Déplacer');
    await press(tester, LogicalKeyboardKey.select);
    await press(tester, LogicalKeyboardKey.arrowLeft);
    // Déjà au bout, et les autres rangées sont hors d'atteinte.
    await press(tester, LogicalKeyboardKey.arrowLeft);
    await press(tester, LogicalKeyboardKey.arrowDown);
    double left(String name) => tester.getTopLeft(find.text(name)).dx;
    expect(left('Sports B'), lessThan(left('Sports A')));
    expect(_focusedText(tester), 'Sports B');
    // Retour : la carte reprend sa place.
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(left('Sports B'), greaterThan(left('Sports A')));
    expect(_focusedText(tester), 'Sports B');

    await hold(LogicalKeyboardKey.select);
    await press(tester, LogicalKeyboardKey.select);
    await press(tester, LogicalKeyboardKey.arrowLeft);
    await press(tester, LogicalKeyboardKey.select);
    expect(find.byType(HomeScreen), findsOneWidget);
    await press(tester, LogicalKeyboardKey.arrowRight);
    expect(_focusedText(tester), 'Sports A');
    await press(tester, LogicalKeyboardKey.arrowLeft);
    expect(_focusedText(tester), 'Sports B');

    await hold(LogicalKeyboardKey.select);
    await press(tester, LogicalKeyboardKey.arrowDown);
    expect(_focusedText(tester), 'Retirer de Ma liste');
    await press(tester, LogicalKeyboardKey.select);
    expect(find.text('Sports B'), findsNothing);
  });

  testWidgets('nouvel épisode : pastille à l’accueil et dans les séries', (
    tester,
  ) async {
    tvScreen(tester);
    final now = DateTime.now().millisecondsSinceEpoch;
    final watching = Watching(library, catalog.vod, profile.server);
    for (final id in [1, 2]) {
      final series = VodTitle(
        kind: TitleKind.series,
        id: id,
        name: 'Titre $id',
      );
      await watching.save(
        VodItem(series, const Episode(id: 2, season: 1, number: 2)),
        const Duration(minutes: 10),
        const Duration(minutes: 40),
      );
    }
    await library
        .into(library.seriesNews)
        .insert(
          SeriesNewsCompanion.insert(
            groupKey: VodItem.groupKeyOf(
              const VodTitle(kind: TitleKind.series, id: 1, name: 'Titre 1'),
            ),
            season: 2,
            episode: 3,
            foundAt: Value(now + 60000),
            checkedAt: now,
          ),
        );
    await tester.pumpWidget(
      IptvApp(
        store: _MemoryStore(),
        catalog: catalog,
        library: library,
        initialProfile: profile,
        createClient: _FakeClient.new,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Nouvel épisode'), findsOneWidget);
    await press(tester, LogicalKeyboardKey.arrowRight);
    await press(tester, LogicalKeyboardKey.select);
    expect(find.text('Continuer à regarder'), findsWidgets);
    expect(find.text('Nouvel épisode'), findsOneWidget);
  });

  testWidgets('au doigt : marquer un épisode laisse la page en place', (
    tester,
  ) async {
    androidTouch = true;
    addTearDown(() => androidTouch = false);
    tester.view
      ..physicalSize = const Size(400, 860)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      IptvApp(
        store: _MemoryStore(),
        catalog: catalog,
        library: library,
        initialProfile: profile,
        createClient: _FakeClient.new,
      ),
    );
    await tester.pumpAndSettle();
    for (final step in ['Séries', 'Drames', 'Titre 0']) {
      await tester.tap(find.text(step).last);
      await tester.pumpAndSettle();
    }
    await tester.drag(find.text('Commencer'), const Offset(0, -250));
    await tester.pumpAndSettle();
    final episode = find.text('1. Épisode 1-1');
    final before = tester.getTopLeft(episode);
    await tester.longPress(episode);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Marquer comme vu'));
    await tester.pumpAndSettle();
    expect(find.text('Épisode marqué vu.'), findsOneWidget);
    expect(tester.getTopLeft(episode), before);
  });

  testWidgets('séries : catégorie, affiche, saison, épisode, retour', (
    tester,
  ) async {
    tvScreen(tester);
    // Un épisode déjà commencé.
    await Watching(library, catalog.vod, profile.server).save(
      VodItem(
        const VodTitle(kind: TitleKind.series, id: 1, name: 'Titre 1'),
        const Episode(id: 2, season: 1, number: 2),
      ),
      const Duration(minutes: 10),
      const Duration(minutes: 40),
    );
    await Watching(library, catalog.vod, profile.server).save(
      VodItem(
        const VodTitle(kind: TitleKind.movie, id: 7, name: 'EN - Un film'),
      ),
      const Duration(minutes: 10),
      const Duration(minutes: 90),
    );
    await tester.pumpWidget(
      IptvApp(
        store: _MemoryStore(),
        catalog: catalog,
        library: library,
        initialProfile: profile,
        createClient: _FakeClient.new,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Continuer à regarder · Séries'), findsOneWidget);
    expect(find.text('Continuer à regarder · Films'), findsOneWidget);
    expect(find.text('Un film'), findsWidgets);
    expect(find.textContaining('Version $appVersion'), findsOneWidget);
    // L'accueil s'ouvre tout en haut; ce qu'on regardait est juste dessous.
    expect(_focusedText(tester), 'Chaînes');
    await press(tester, LogicalKeyboardKey.arrowDown);
    expect(_focusedText(tester), 'Titre 1');
    expect(find.text('S1 É2 · 30 min'), findsOneWidget);
    await press(tester, LogicalKeyboardKey.arrowRight);
    expect(_focusedText(tester), 'Titre 1');
    await press(tester, LogicalKeyboardKey.arrowUp);
    expect(_focusedText(tester), 'Chaînes');
    await press(tester, LogicalKeyboardKey.arrowRight);
    expect(_focusedText(tester), 'Séries');
    await press(tester, LogicalKeyboardKey.select);
    expect(find.text('S1 É2 · 30 min'), findsOneWidget);
    expect(_focusedText(tester), 'En vedette');
    await press(tester, LogicalKeyboardKey.arrowRight);
    expect(_focusedText(tester), 'Titre 1');

    await press(tester, LogicalKeyboardKey.arrowLeft);
    expect(_focusedText(tester), 'En vedette');
    await press(tester, LogicalKeyboardKey.arrowDown);
    await press(tester, LogicalKeyboardKey.select);
    await press(tester, LogicalKeyboardKey.arrowRight);
    expect(_focusedText(tester), 'Titre 0');
    await press(tester, LogicalKeyboardKey.arrowDown);
    expect(_focusedText(tester), 'Titre 4');
    await press(tester, LogicalKeyboardKey.arrowRight);
    await press(tester, LogicalKeyboardKey.arrowLeft);
    expect(_focusedText(tester), 'Titre 4');
    await press(tester, LogicalKeyboardKey.arrowLeft);
    expect(_focusedText(tester), 'Drames');
    await press(tester, LogicalKeyboardKey.arrowRight);
    await press(tester, LogicalKeyboardKey.arrowUp);
    await press(tester, LogicalKeyboardKey.arrowRight);
    expect(_focusedText(tester), 'Titre 1');

    await press(tester, LogicalKeyboardKey.select);
    expect(_focusedText(tester), 'Continuer : S1 É2');
    expect(find.text('Reste 30 min'), findsOneWidget);
    await press(tester, LogicalKeyboardKey.arrowDown);
    expect(_focusedText(tester), 'Saison 1');
    await press(tester, LogicalKeyboardKey.arrowRight);
    await press(tester, LogicalKeyboardKey.arrowRight);
    expect(_focusedText(tester), 'Saison 2');
    await press(tester, LogicalKeyboardKey.select);
    expect(find.text('1. Épisode 2-1'), findsOneWidget);
    await press(tester, LogicalKeyboardKey.arrowLeft);
    await press(tester, LogicalKeyboardKey.select);
    await press(tester, LogicalKeyboardKey.arrowDown);
    expect(_focusedText(tester), startsWith('2. '));
    // Déjà vu ailleurs : OK maintenu, puis « Marquer comme vu ».
    Future<void> hold() async {
      await tester.sendKeyDownEvent(LogicalKeyboardKey.select);
      await tester.sendKeyRepeatEvent(LogicalKeyboardKey.select);
      await tester.pumpAndSettle();
      await tester.sendKeyUpEvent(LogicalKeyboardKey.select);
      await tester.pumpAndSettle();
    }

    await hold();
    expect(_focusedText(tester), 'Marquer comme vu');
    await press(tester, LogicalKeyboardKey.select);
    expect(find.text('2 épisodes marqués vus.'), findsOneWidget);
    expect(find.text('Vu'), findsNWidgets(2));
    expect(find.text('Continuer : S1 É3'), findsOneWidget);
    expect(_focusedText(tester), startsWith('2. '));
    await hold();
    expect(_focusedText(tester), 'Marquer comme non vu');
    await press(tester, LogicalKeyboardKey.select);
    expect(find.text('Reste 30 min'), findsOneWidget);
    expect(_focusedText(tester), startsWith('2. '));
    await press(tester, LogicalKeyboardKey.arrowUp);
    await press(tester, LogicalKeyboardKey.arrowUp);
    expect(_focusedText(tester), 'Continuer : S1 É2');

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Titre 4'), findsWidgets);

    // La section ouverte laisse sa rangée à l'accueil.
    for (var i = 0; i < 4 && find.text('Chaînes').evaluate().isEmpty; i++) {
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
    }
    expect(find.text('Séries · Drames'), findsOneWidget);
    expect(_focusedText(tester), 'Séries');
    await press(tester, LogicalKeyboardKey.arrowDown);
    await press(tester, LogicalKeyboardKey.arrowDown);
    expect(_focusedText(tester), 'Un film');
    await press(tester, LogicalKeyboardKey.arrowDown);
    expect(_focusedText(tester), startsWith('Titre '));
    final row = tester.getRect(find.text('Séries · Drames'));
    expect(row.top, greaterThan(0));
    expect(row.bottom, lessThan(540));
  });

  testWidgets('match du Canadien : annoncé, puis ouvert ou associé', (
    tester,
  ) async {
    tvScreen(tester);
    var now = DateTime.now();
    final start = now.add(const Duration(hours: 5)).toUtc();
    await tester.pumpWidget(
      IptvApp(
        store: _MemoryStore(),
        catalog: catalog,
        library: library,
        initialProfile: profile,
        createClient: _FakeClient.new,
        createHockey: () => Hockey(
          httpClient: MockClient(
            (_) async => http.Response(
              '{"games": [{"startTimeUTC": "${start.toIso8601String()}",'
              '"homeTeam": {"abbrev": "BOS", "commonName": {"default": "Bruins"}},'
              '"awayTeam": {"abbrev": "MTL"},'
              '"tvBroadcasts": [{"countryCode": "CA", "network": "TVAS"}]}]}',
              200,
            ),
          ),
          file: () async => throw const FileSystemException(),
          clock: () => now,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Bruins – Canadien'), findsOneWidget);
    expect(find.textContaining(' · TVA Sports'), findsOneWidget);
    await press(tester, LogicalKeyboardKey.arrowDown);
    expect(_focusedText(tester), 'Bruins – Canadien');
    await press(tester, LogicalKeyboardKey.select);
    expect(find.textContaining('30 minutes avant'), findsOneWidget);

    // À l'heure du match, sans TVA Sports dans la liste : on la choisit.
    now = start.subtract(const Duration(minutes: 12)).toLocal();
    await tester.pump(const Duration(minutes: 1));
    await tester.pumpAndSettle();
    expect(find.text('Dans 12 min · TVA Sports'), findsOneWidget);
    await press(tester, LogicalKeyboardKey.select);
    expect(find.byType(TextField), findsOneWidget);
  });

  Future<void> open(WidgetTester tester) => tester.pumpWidget(
    IptvApp(
      store: _MemoryStore(),
      catalog: catalog,
      library: library,
      initialProfile: profile,
      createClient: _FakeClient.new,
      opening: true,
    ),
  );

  testWidgets('ouverture : les trois se rejoignent, puis l’accueil', (
    tester,
  ) async {
    tvScreen(tester);
    await open(tester);
    await tester.pump();
    await tester.pump(const Duration(seconds: 5));
    expect(find.byType(Opening), findsOneWidget);
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(find.byType(Opening), findsNothing);
    expect(_focusedText(tester), 'Chaînes');
  });

  testWidgets('ouverture : une touche la passe sans agir sur l’accueil', (
    tester,
  ) async {
    tvScreen(tester);
    await open(tester);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.sendKeyEvent(LogicalKeyboardKey.select);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();
    expect(find.byType(Opening), findsNothing);
    expect(_focusedText(tester), 'Chaînes');
    await press(tester, LogicalKeyboardKey.select);
    expect(_focusedText(tester), 'Sports');
  });

  testWidgets('mise à jour offerte même sans liste', (tester) async {
    tvScreen(tester);
    await tester.runAsync(catalog.clear);
    await tester.pumpWidget(
      IptvApp(
        store: _MemoryStore(),
        catalog: catalog,
        library: library,
        initialProfile: profile,
        createClient: _FailingClient.new,
        createUpdates: () => Updates(
          supported: true,
          processor: () async => null,
          folder: () async => throw const FileSystemException(),
          httpClient: MockClient(
            (_) async => http.Response(
              '{"version": "99.0.0", "commit": "${'c' * 40}", "sha256": "x",'
              '"notes": "Du neuf"}',
              200,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Réessayer'), findsOneWidget);
    await tester.tap(find.text('Mise à jour 99.0.0'));
    await tester.pumpAndSettle();
    expect(find.text('Version 99.0.0'), findsOneWidget);
    expect(find.text('Pas assez de place sur cet appareil.'), findsOneWidget);
    await press(tester, LogicalKeyboardKey.arrowDown);
    await press(tester, LogicalKeyboardKey.select);
    expect(find.byType(HomeScreen), findsOneWidget);
  });

  testWidgets('tendances : la clé, la rangée, la période, la version', (
    tester,
  ) async {
    tvScreen(tester);
    final asked = <String>{};
    const versions = ['FR - Le Grand Film (2026)', 'EN - Le Grand Film (2026)'];
    await tester.runAsync(
      () => catalog.vod.replace(
        TitleKind.movie,
        const [LiveCategory(id: '1', name: 'Films')],
        [
          for (final (i, name) in versions.indexed)
            VodTitle(
              kind: TitleKind.movie,
              id: 900 + i,
              name: name,
              categoryId: '1',
            ),
        ],
        DateTime.now(),
      ),
    );
    await tester.pumpWidget(
      IptvApp(
        store: _MemoryStore(),
        catalog: catalog,
        library: library,
        initialProfile: profile,
        createClient: _FakeClient.new,
        createTrends: () => Trends(
          httpClient: MockClient((request) async {
            asked.add(request.url.path);
            return http.Response(
              '{"results": [{"id": 1, "title": "Absent",'
              '"release_date": "2026-12-01"}, {"id": 2,'
              '"title": "Le Grand Film", "release_date": "2026-12-01"}]}',
              200,
            );
          }),
          file: () async => throw const FileSystemException(),
          store: _MemoryTrendsKey(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Tendances'), findsNothing);
    await openSettings(tester);
    await tester.tap(find.byIcon(Icons.trending_up));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'a1' * 16);
    await tester.tap(find.text('Enregistrer'));
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Tendances'), findsOneWidget);
    // Le bouton, puis la rangée.
    expect(find.text('Films'), findsNWidgets(2));
    expect(find.text('Absent'), findsNothing);
    expect(asked, isNot(contains('/3/discover/movie')));
    await tester.tap(find.text('Mois'));
    await tester.pumpAndSettle();
    expect(asked, contains('/3/discover/movie'));
    expect(find.text('2 versions'), findsOneWidget);
    await tester.ensureVisible(find.text('2 versions'));
    await tester.tap(find.text('2 versions'));
    await tester.pumpAndSettle();
    expect(find.byType(SimpleDialog), findsOneWidget);
    await press(tester, LogicalKeyboardKey.arrowDown);
    await press(tester, LogicalKeyboardKey.select);
    expect(find.byType(MovieScreen), findsOneWidget);
    // 172 « secondes » : le fournisseur voulait dire des minutes.
    expect(find.textContaining('2 min'), findsNothing);
  });
}

class _FailingClient extends _FakeClient {
  _FailingClient(super.profile);

  @override
  Future<List<LiveCategory>> liveCategories() async =>
      throw const XtreamException('Serveur injoignable.');
}

class _MemoryTrendsKey implements TrendsKey {
  String? _key;

  @override
  Future<String?> load() async => _key;

  @override
  Future<void> save(String? key) async => _key = key;
}
