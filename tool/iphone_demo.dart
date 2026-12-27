// L'appli branchée au faux serveur, qui se promène toute seule. Sert à voir les
// écrans dans un iPhone simulé, sans vrai compte.
import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:iptv/catalog/catalog.dart';
import 'package:iptv/catalog/database.dart';
import 'package:iptv/favorites/library_database.dart';
import 'package:iptv/main.dart';
import 'package:iptv/profile/profile_store.dart';
import 'package:iptv/xtream/models.dart';
import 'package:material_ui/material_ui.dart';
import 'package:media_kit/media_kit.dart';

/// Texte à toucher, ou `<` pour revenir.
const _walk = ['Chaînes', 'Sports', 'Test Sports', '<', '<', '<', 'Films'];
const _pause = Duration(seconds: 12);

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  MediaKit.ensureInitialized();
  runApp(
    IptvApp(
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
  for (final step in _walk) {
    await Future<void>.delayed(_pause);
    debugPrint('DEMO $step');
    if (step == '<') {
      final route = _find((w) => w is Scaffold);
      if (route != null) await Navigator.of(route).maybePop();
      continue;
    }
    final target = _find((w) => w is Text && (w.data ?? '').contains(step));
    final box = target?.renderObject;
    if (box is! RenderBox) {
      debugPrint('DEMO introuvable : $step');
      continue;
    }
    final at = box.localToGlobal(box.size.center(Offset.zero));
    GestureBinding.instance
      ..handlePointerEvent(PointerDownEvent(pointer: 9, position: at))
      ..handlePointerEvent(PointerUpEvent(pointer: 9, position: at));
  }
}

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
