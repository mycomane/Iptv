// L'appli branchée au faux serveur, qui se promène toute seule. Sert à voir les
// écrans dans un téléphone simulé, sans vrai compte. Avec BOUTIQUE, elle essaie
// puis achète Trivue dans un faux magasin.
import 'dart:async';
import 'dart:io';

import 'package:flutter/gestures.dart';
import 'package:iptv/catalog/catalog.dart';
import 'package:iptv/catalog/database.dart';
import 'package:iptv/favorites/library_database.dart';
import 'package:iptv/lang.dart';
import 'package:iptv/main.dart';
import 'package:iptv/shop/edition.dart';
import 'package:iptv/shop/license.dart';
import 'package:iptv/shop/shop.dart';
import 'package:iptv/shop/storefront.dart';
import 'package:iptv/ui/touch.dart';
import 'package:http/http.dart' as http;
import 'package:iptv/profile/profile_store.dart';
import 'package:iptv/sheet/title_sheet.dart';
import 'package:iptv/trends/trends.dart';
import 'package:iptv/xtream/models.dart';
import 'package:material_ui/material_ui.dart';
import 'package:media_kit/media_kit.dart';

/// Une photo, puis le geste suivant : un texte à toucher, `<` pour revenir, `.`
/// pour montrer les boutons du lecteur en touchant l'image, `+` pour
/// descendre dans la page, `!` devant un texte pour y garder le doigt, ou rien.
const _walk = [
  ('accueil', 'Chaînes'),
  ('chaines', 'Sports'),
  ('sports', 'CA: Test Sports HD'),
  ('direct', '.'),
  ('direct-boutons', 'Plein écran'),
  ('couche', '.'),
  ('couche-boutons', 'Détails'),
  ('couche-details', 'Envoyer à la télé'),
  ('tele-liste', 'Simulateur'),
  ('tele-debut', ''),
  ('tele-attente', ''),
  ('tele2-attente', 'Revenir sur l’iPhone'),
  ('tele-retour', '<'),
  ('retour', '<'),
  ('retour2', '<'),
  ('accueil2', 'Films'),
  ('films', 'Catégorie 10'),
  ('affiches', 'numéro 55'),
  ('fiche', 'Ma liste'),
  ('fiche-liste', 'Lire'),
  ('film', '.'),
  ('film-boutons', 'Envoyer à la télé'),
  ('film-liste', 'Simulateur'),
  ('film-tele', ''),
  ('film-tele-attente', 'Avancer'),
  ('film-saut', ''),
  ('film-saut-attente', 'Revenir sur l’iPhone'),
  ('film-revenu', ''),
  ('film-attente', '<'),
  ('fiche2', '<'),
  ('affiches2', 'numéro 50'),
  ('fiche3', 'Lire'),
  ('film2', ''),
  ('film2-attente', '<'),
  ('fiche4', '<'),
  ('affiches3', '<'),
  ('films2', '<'),
  ('accueil3', 'Séries'),
  ('series', 'Catégorie 20'),
  ('affiches4', 'numéro 55'),
  ('serie', '+'),
  ('serie-milieu', 'Saison 2'),
  ('serie-saison', '!2. '),
  ('serie-menu', 'Marquer comme vu'),
  ('serie-vue', '+'),
  ('serie-bas', '<'),
  ('affiches5', '<'),
  ('series2', '<'),
  ('accueil4', ''),
];

/// Seulement l'envoi d'une chaîne puis d'un film.
const _sendWalk = [
  ('accueil', 'Chaînes'),
  ('chaines', 'Sports'),
  ('sports', 'CA: Test Sports HD'),
  ('direct', '.'),
  ('direct-boutons', 'Plein écran'),
  ('couche', '.'),
  ('couche-boutons', 'Détails'),
  ('couche-details', 'Envoyer à la télé'),
  ('tele-liste', 'Simulateur'),
  ('tele-debut', ''),
  ('tele-attente', ''),
  ('tele2-attente', 'Revenir sur l’iPhone'),
  ('tele-retour', '<'),
  ('retour', '<'),
  ('retour2', '<'),
  ('accueil2', 'Films'),
  ('films', 'Catégorie 10'),
  ('affiches', 'numéro 55'),
  ('fiche', 'Lire'),
  ('film', '.'),
  ('film-boutons', 'Envoyer à la télé'),
  ('film-liste', 'Simulateur'),
  ('film-tele', ''),
  ('film-tele-attente', 'Avancer'),
  ('film-saut', ''),
  ('film-saut-attente', 'Revenir sur l’iPhone'),
  ('film-revenu', ''),
  ('film-attente', ''),
];

/// La version des magasins, dans la langue de l'appareil.
final _shopWalk = [
  ('accueil', tr('Chaînes', 'Channels')),
  ('chaines', 'Sports'),
  ('sports', 'CA: Test Sports HD'),
  ('essai', tr('Commencer mes 7 jours', 'Start my 7 days')),
  ('direct', ''),
  ('direct-image', '.'),
  ('direct-boutons', tr('Détails', 'Details')),
  ('direct-details', '<'),
  ('retour', '<'),
  ('retour2', '<'),
  ('accueil2', tr('Films', 'Movies')),
  ('films', 'Catégorie 10'),
  ('affiches', 'numéro 55'),
  ('fiche', tr('Lire', 'Play')),
  ('film', ''),
  ('film-image', '.'),
  ('film-boutons', '<'),
  ('fiche2', '<'),
  ('affiches2', '<'),
  ('films2', '<'),
  ('accueil3', tr('Séries', 'Series')),
  ('series', 'Catégorie 20'),
  ('affiches3', 'numéro 55'),
  ('serie', tr('Ma liste', 'My List')),
  ('serie-liste', tr('Commencer', 'Start')),
  ('episode', ''),
  ('episode-image', '<'),
  ('serie2', '<'),
  ('affiches4', '<'),
  ('series2', '<'),
  // Le fournisseur vient d'ajouter un épisode.
  ('nouvel-episode', tr('S1 É1', 'S1 E1')),
  ('episode2', ''),
  ('episode2-image', '<'),
  ('episode-vu', tr('Séries', 'Series')),
  // S'ouvre sur « Continuer à regarder ».
  ('continuer', '<'),
  ('series3', 'Catégorie 20'),
  ('affiches5', 'numéro 55'),
  ('serie3', '+'),
  ('serie-milieu', tr('Saison 2', 'Season 2')),
  ('serie-saison', '!2. '),
  ('serie-menu', tr('Marquer comme vu', 'Mark as watched')),
  ('serie-vue', '<'),
  ('affiches6', '<'),
  ('series4', '<'),
  ('accueil-vu', tr('Équipe favorite', 'Favorite team')),
  ('equipe', '<'),
  ('accueil4', tr('Mon compte', 'My account')),
  ('compte', '<'),
  ('accueil5', tr('Trivue à vie', 'Trivue for life')),
  ('achat', tr('Acheter Trivue à vie', 'Buy Trivue for life')),
  ('accueil6', tr('Trivue à vie', 'Trivue for life')),
  ('merci', tr('Terminé', 'Done')),
  ('accueil7', tr('Chaînes', 'Channels')),
  ('chaines2', 'Sports'),
  ('sports2', 'CA: Test Sports HD'),
  ('direct2', ''),
  ('direct2-image', '.'),
  ('direct2-boutons', tr('Plein écran', 'Full screen')),
  ('plein-attente', ''),
  ('plein-image', ''),
];

/// On dépose ici le nom de la photo à prendre, et le script l'efface quand elle
/// est prise. Le simulateur d'iPhone partage les fichiers du Mac.
final _request = File(
  Platform.isAndroid
      ? '/data/data/com.mycomane.iptv/files/demo'
      : '/tmp/iphone_demo',
);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await findTouch();
  MediaKit.ensureInitialized();
  SheetImage.host = 'http://127.0.0.1:9300/art';
  runApp(
    IptvApp(
      opening: true,
      storefront: shopEdition
          ? Storefront(license: License(shop: _DemoShop()))
          : null,
      createTrends: () => Trends(
        httpClient: _FakeTmdb(),
        file: () async => throw const FileSystemException(),
        store: const _DemoKey(),
      ),
      store: const ProfileStore(),
      catalog: Catalog(CatalogDatabase.onDevice()),
      library: LibraryDatabase.onDevice(),
      initialProfile: XtreamProfile(
        name: 'Démo',
        server: Uri.parse('http://127.0.0.1:9300'),
        username: 'demo',
        password: 'secret',
      ),
    ),
  );
  unawaited(_run());
}

Future<void> _run() async {
  // L'ouverture, puis l'accueil.
  await Future<void>.delayed(const Duration(seconds: 12));
  for (final (photo, step)
      in shopEdition
          ? _shopWalk
          : const bool.fromEnvironment('ENVOI')
          ? _sendWalk
          : _walk) {
    final wait = switch (photo.split('-').last) {
      'boutons' => 1,
      // La rotation est-elle seulement lente ?
      'attente' => 15,
      // L'accueil revoit les séries chaque minute.
      _ when photo == 'nouvel-episode' => 70,
      _ => 4,
    };
    await Future<void>.delayed(Duration(seconds: wait));
    if (photo.endsWith('-image')) await _picture();
    _request.writeAsStringSync(photo);
    while (_request.existsSync()) {
      await Future<void>.delayed(const Duration(milliseconds: 200));
    }
    if (step.isEmpty) continue;
    if (step == '+') {
      final page = _find((w) => w is SingleChildScrollView);
      Scrollable.of(_inside(page!)).position
          .moveTo(Scrollable.of(_inside(page)).position.pixels + 560);
      continue;
    }
    if (step == '<') {
      final screen = _find((w) => w is Scaffold);
      if (screen != null) await Navigator.of(screen).maybePop();
      continue;
    }
    if (step == '.') {
      // Toucher l'image pendant que les boutons sont là les cacherait.
      var shown = true;
      for (var i = 0; shown && i < 40; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 500));
        shown = _find((w) => w is Tooltip && w.message == 'Pause') != null;
      }
      if (!shown) _tapImage();
      continue;
    }
    final hold = step.startsWith('!');
    final name = hold ? step.substring(1) : step;
    var target = _named(name);
    if (target == null) {
      // Un Mac lent : les boutons du lecteur se sont cachés entre-temps.
      _tapImage();
      await Future<void>.delayed(const Duration(seconds: 1));
      target = _named(name);
    }
    final box = target?.renderObject;
    if (box is RenderBox) {
      final at = box.localToGlobal(box.size.center(Offset.zero));
      hold ? await _hold(at) : _tap(at);
    }
  }
  _request.writeAsStringSync('fin');
}

/// Attend que la vidéo joue : aucun message d'attente pendant trois secondes.
Future<void> _picture() async {
  final messages = [
    tr('Mise en réserve', 'Buffering'),
    tr('Connexion', 'Connect'),
    tr('Un instant', 'One moment'),
  ];
  for (var tries = 0, calm = 0; calm < 6 && tries < 180; tries++) {
    await Future<void>.delayed(const Duration(milliseconds: 500));
    final busy = _find(
      (w) => w is Text && messages.any((m) => (w.data ?? '').startsWith(m)),
    );
    calm = busy == null ? calm + 1 : 0;
  }
}

Element? _named(String step) =>
    _find((w) => w is Text && w.data == step) ??
    _find((w) => w is Tooltip && w.message == step) ??
    _find((w) => w is Text && (w.data ?? '').contains(step));

void _tapImage() {
  final view = WidgetsBinding.instance.platformDispatcher.views.first;
  _tap((view.physicalSize / view.devicePixelRatio).center(Offset.zero));
}

/// Un élément à l'intérieur de la zone qui défile.
Element _inside(Element page) {
  var at = page;
  while (Scrollable.maybeOf(at) == null || at.widget is! Column) {
    late Element child;
    at.visitChildren((e) => child = e);
    at = child;
  }
  return at;
}

/// Un magasin qui accepte tout.
class _DemoShop implements Shop {
  bool _owned = false;
  DateTime? _trial;

  Bought get _now => (owned: _owned, trialStart: _trial);

  @override
  bool get sellsTrial => true;
  @override
  Future<String?> price() async => tr(r'19,99 $', r'$14.99');
  @override
  Future<Bought> bought() async => _now;
  @override
  Future<Bought> restore() async => _now;
  @override
  Future<Bought> identify(String? account) async => _now;

  @override
  Future<Bought?> buy() async {
    _owned = true;
    return _now;
  }

  @override
  Future<Bought?> startTrial() async {
    _trial = DateTime.now();
    return _now;
  }
}

/// TMDB, joué par le faux serveur.
class _FakeTmdb extends http.BaseClient {
  final _client = http.Client();

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) => _client.send(
    http.Request(
      'GET',
      request.url.replace(scheme: 'http', host: '127.0.0.1', port: 9300),
    ),
  );
}

class _DemoKey implements TrendsKey {
  const _DemoKey();

  @override
  Future<String?> load() async => 'demo';

  @override
  Future<void> save(String? key) async {}
}

Future<void> _hold(Offset at) async {
  GestureBinding.instance.handlePointerEvent(
    PointerDownEvent(pointer: 9, position: at),
  );
  await Future<void>.delayed(const Duration(seconds: 1));
  GestureBinding.instance.handlePointerEvent(
    PointerUpEvent(pointer: 9, position: at),
  );
}

void _tap(Offset at) => GestureBinding.instance
  ..handlePointerEvent(PointerDownEvent(pointer: 9, position: at))
  ..handlePointerEvent(PointerUpEvent(pointer: 9, position: at));

/// Le dernier en date : l'écran du dessus.
Element? _find(bool Function(Widget) wanted) {
  Element? found;
  void visit(Element element) {
    if (wanted(element.widget)) found = element;
    element.debugVisitOnstageChildren(visit);
  }

  WidgetsBinding.instance.rootElement?.visitChildren(visit);
  return found;
}
