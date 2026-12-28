import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import '../catalog/channel_name.dart';

/// L'équipe favorite : un simple nom, cherché dans le guide des chaînes de Ma
/// liste. Aucune ligue, aucun horaire ni logo ne vient d'ailleurs.
class Team extends ChangeNotifier {
  Team({Future<File> Function()? file}) : _file = file ?? _onDevice;

  final Future<File> Function() _file;
  bool _disposed = false;

  static Future<File> _onDevice() async =>
      File('${(await getApplicationSupportDirectory()).path}/equipe.txt');

  /// Tel que tapé. `null` : pas d'équipe.
  String? name;

  Future<void> load() async {
    try {
      final text = (await (await _file()).readAsString()).trim();
      name = text.isEmpty ? null : text;
    } on Exception {
      // Pas encore d'équipe.
    }
    if (!_disposed) notifyListeners();
  }

  /// Vide : plus d'équipe.
  Future<void> choose(String text) async {
    final trimmed = text.trim();
    name = trimmed.isEmpty ? null : trimmed;
    if (!_disposed) notifyListeners();
    try {
      await (await _file()).writeAsString(trimmed);
    } on Exception {
      // Le choix vaut jusqu'à la fermeture de l'appli.
    }
  }

  /// Tous les mots du nom, sans accents ni majuscules, à la suite.
  bool isIn(String title) {
    final wanted = ChannelName.wordsIn(name ?? '');
    return wanted.isNotEmpty &&
        ' ${ChannelName.wordsIn(title).join(' ')} '.contains(
          ' ${wanted.join(' ')} ',
        );
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
