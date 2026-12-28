// L'appli branchée au faux serveur, qui se promène toute seule. Sert à voir les
// écrans dans un iPhone simulé, sans vrai compte.
import 'dart:async';
import 'dart:io';

import 'package:flutter/gestures.dart';
import 'package:iptv/catalog/catalog.dart';
import 'package:iptv/catalog/database.dart';
import 'package:iptv/favorites/library_database.dart';
import 'package:iptv/main.dart';
import 'package:http/http.dart' as http;
import 'package:iptv/profile/profile_store.dart';
import 'package:iptv/sheet/title_sheet.dart';
import 'package:iptv/trends/trends.dart';
import 'package:iptv/xtream/models.dart';
import 'package:material_ui/material_ui.dart';
import 'package:media_kit/media_kit.dart';

/// Une photo, puis le geste suivant : un texte à toucher, `<` pour revenir, `.`
/// pour montrer les boutons du lecteur en touchant l'image, `+` pour
/// descendre dans la page, ou rien.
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
  ('film-boutons', ''),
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
  ('serie-milieu', '+'),
  ('serie-bas', '<'),
  ('affiches5', '<'),
  ('series2', '<'),
  ('accueil4', ''),
];

/// Le simulateur partage les fichiers du Mac : on dépose ici le nom de la photo
/// à prendre, et le script l'efface quand elle est prise.
final _request = File('/tmp/iphone_demo');

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  MediaKit.ensureInitialized();
  SheetImage.host = 'http://127.0.0.1:9300/art';
  runApp(
    IptvApp(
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
  await Future<void>.delayed(const Duration(seconds: 8));
  for (final (photo, step) in _walk) {
    final wait = switch (photo.split('-').last) {
      'boutons' => 1,
      // La rotation est-elle seulement lente ?
      'attente' => 15,
      _ => 4,
    };
    await Future<void>.delayed(Duration(seconds: wait));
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
      while (_find((w) => w is Tooltip && w.message == 'Pause') != null) {
        await Future<void>.delayed(const Duration(milliseconds: 500));
      }
      _tapImage();
      continue;
    }
    var target = _named(step);
    if (target == null) {
      // Un Mac lent : les boutons du lecteur se sont cachés entre-temps.
      _tapImage();
      await Future<void>.delayed(const Duration(seconds: 1));
      target = _named(step);
    }
    final box = target?.renderObject;
    if (box is RenderBox) _tap(box.localToGlobal(box.size.center(Offset.zero)));
  }
  _request.writeAsStringSync('fin');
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
