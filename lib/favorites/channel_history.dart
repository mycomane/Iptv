import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import '../catalog/catalog.dart';
import '../catalog/channel_name.dart';
import '../xtream/models.dart';

typedef WatchedChannel = ({LiveChannel channel, DateTime at});

/// Les dernières chaînes regardées sur cet appareil. Rien ne sort d'ici.
class ChannelHistory extends ChangeNotifier {
  ChannelHistory({Future<File> Function()? file, this._clock})
    : _file = file ?? _onDevice {
    _writing = _load();
  }

  static final instance = ChannelHistory();

  static const _limit = 20;

  final Future<File> Function() _file;
  final DateTime Function()? _clock;

  /// Par nom : les numéros changent avec le fournisseur.
  final _channels = <String, WatchedChannel>{};
  late Future<void> _writing;

  bool get isEmpty => _channels.isEmpty;

  static Future<File> _onDevice() async =>
      File('${(await getApplicationSupportDirectory()).path}/channels.json');

  /// La chaîne vient de s'ouvrir.
  void opened(LiveChannel channel) {
    // Retirée puis remise : la dernière ouverte est toujours à la fin.
    _channels.remove(channel.name);
    _channels[channel.name] = (
      channel: channel,
      at: _clock?.call() ?? DateTime.now(),
    );
    while (_channels.length > _limit) {
      _channels.remove(_channels.keys.first);
    }
    _changed();
  }

  void forget(LiveChannel channel) {
    if (_channels.remove(channel.name) != null) _changed();
  }

  /// De la dernière regardée à la plus ancienne.
  List<WatchedChannel> recent() => [..._channels.values.toList().reversed];

  /// La même chaîne dans la liste actuelle, même après un changement de
  /// fournisseur.
  static Future<LiveChannel?> locate(
    Catalog catalog,
    LiveChannel channel,
  ) async {
    final same = await catalog.byStreamId(channel.streamId);
    for (final found in same) {
      if (found.channel.name == channel.name) return found.channel;
    }
    final named = await catalog.byBaseName(
      ChannelName.parse(channel.name).base,
    );
    for (final found in named) {
      if (found.channel.name == channel.name) return found.channel;
    }
    return named.firstOrNull?.channel;
  }

  @visibleForTesting
  void clear() => _channels.clear();

  /// Attend la fin des écritures.
  Future<void> flush() => _writing;

  void _changed() {
    _writing = _writing.then((_) => _save());
    notifyListeners();
  }

  Future<void> _load() async {
    try {
      final rows = jsonDecode(await (await _file()).readAsString()) as List;
      final saved = [
        for (final row in rows.cast<Map<String, dynamic>>())
          (
            channel: LiveChannel(
              streamId: row['id'] as int,
              name: row['name'] as String,
              categoryId: row['category'] as String?,
              logo: row['logo'] as String?,
              epgChannelId: row['epg'] as String?,
            ),
            at: DateTime.fromMillisecondsSinceEpoch(row['at'] as int),
          ),
      ];
      // Une chaîne ouverte pendant la lecture du fichier reste la dernière.
      final since = {..._channels};
      _channels
        ..clear()
        ..addAll({for (final w in saved) w.channel.name: w})
        ..removeWhere((name, _) => since.containsKey(name))
        ..addAll(since);
      notifyListeners();
    } on Object {
      // Absent ou abîmé : on repart à vide.
    }
  }

  Future<void> _save() async {
    try {
      final file = await _file();
      final partial = File('${file.path}.tmp');
      await partial.writeAsString(
        jsonEncode([
          for (final (:channel, :at) in _channels.values)
            {
              'id': channel.streamId,
              'name': channel.name,
              'category': channel.categoryId,
              'logo': channel.logo,
              'epg': channel.epgChannelId,
              'at': at.millisecondsSinceEpoch,
            },
        ]),
      );
      await partial.rename(file.path);
    } on Object {
      // L'historique ne doit jamais gêner la lecture.
    }
  }
}
