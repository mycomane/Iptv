import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

import '../catalog/catalog.dart';
import '../catalog/channel_name.dart';
import '../favorites/favorites.dart';
import '../xtream/models.dart';
import 'game.dart';

/// L'horaire du Canadien et la chaîne de chaque diffuseur.
///
/// L'horaire public de la LNH n'est ni officiel ni garanti : on garde le dernier
/// reçu, et sans horaire le bouton disparaît.
class Hockey extends ChangeNotifier {
  Hockey({http.Client? httpClient, Future<File> Function()? file, this._clock})
    : _http = httpClient ?? http.Client(),
      _file = file ?? _onDevice;

  static final _schedule = Uri.https(
    'api-web.nhle.com',
    '/v1/club-schedule-season/${Game.team}/now',
  );
  static const _timeout = Duration(seconds: 20);

  /// Les diffuseurs changent parfois le jour même.
  static const _maxAge = Duration(hours: 6);
  static const _retry = Duration(minutes: 15);

  final http.Client _http;
  final Future<File> Function() _file;
  final DateTime Function()? _clock;
  List<Game> _games = const [];

  /// Chaîne choisie par l'usager pour un diffuseur.
  Map<String, String> _chosen = {};
  DateTime? _refreshedAt;
  DateTime? _triedAt;
  bool _read = false;
  bool _busy = false;
  bool _disposed = false;

  DateTime get now => _clock?.call() ?? DateTime.now();

  /// Le match en cours, sinon le prochain.
  Game? get next => _games.where((g) => !g.isOver(now)).firstOrNull;

  static Future<File> _onDevice() async =>
      File('${(await getApplicationSupportDirectory()).path}/hockey.json');

  Future<void> refreshIfOld() async {
    if (_busy) return;
    _busy = true;
    try {
      if (!_read) {
        await _load();
        _read = true;
        _notify();
      }
      bool recent(DateTime? at, Duration age) =>
          at != null && now.difference(at) < age;
      if (recent(_refreshedAt, _maxAge) || recent(_triedAt, _retry)) return;
      _triedAt = now;
      final response = await _http.get(_schedule).timeout(_timeout);
      if (response.statusCode != 200) return;
      final json = jsonDecode(utf8.decode(response.bodyBytes));
      final list = json is Map<String, dynamic> ? json['games'] : null;
      if (list is! List || _disposed) return;
      final games = [
        for (final game in list.whereType<Map<String, dynamic>>())
          ?Game.fromNhl(game),
      ]..sort((a, b) => a.start.compareTo(b.start));
      // Un format qui change ne doit pas effacer ce qu'on sait. L'été, la liste
      // est vraiment vide.
      if (games.isEmpty && list.isNotEmpty) return;
      _games = games;
      _refreshedAt = now;
      await _save();
      _notify();
    } on Exception {
      // On garde le dernier horaire, et on réessaiera.
    } finally {
      _busy = false;
    }
  }

  /// La chaîne du premier diffuseur que l'abonnement contient : celle choisie
  /// par l'usager, sinon un favori, sinon la liste.
  Future<LiveChannel?> channelFor(
    Game game,
    Catalog catalog,
    Favorites favorites,
  ) async {
    for (final network in game.networks) {
      final names = [
        if (_chosen[network] case final chosen?) ChannelName.parse(chosen),
        for (final base in _bases(network)) ChannelName.parse('ca| $base'),
      ];
      for (final name in names) {
        bool same(LiveChannel channel) {
          final other = ChannelName.parse(channel.name);
          return other.base == name.base && other.fitsCountry(name);
        }

        for (final favorite in favorites.items) {
          if (favorite.state == FavoriteState.ready && same(favorite.channel)) {
            return favorite.channel;
          }
        }
        final found = [
          for (final f in await catalog.byBaseName(name.base))
            if (same(f.channel)) f.channel,
        ];
        if (found.isNotEmpty) {
          return found.reduce(
            (a, b) =>
                ChannelName.parse(b.name).quality >
                    ChannelName.parse(a.name).quality
                ? b
                : a,
          );
        }
      }
    }
    return null;
  }

  /// Retient [channel] pour le diffuseur principal de [game].
  Future<void> choose(Game game, LiveChannel channel) async {
    final network = game.networks.firstOrNull;
    if (network == null) return;
    _chosen[network] = channel.name;
    await _save();
  }

  /// Noms possibles du diffuseur chez un fournisseur.
  static List<String> _bases(String network) => switch (network) {
    'RDS2' => ['rds 2', 'rds2'],
    'TVAS' => ['tva sports', 'tva sports 1', 'tvasports', 'tva sport'],
    'TVAS2' => ['tva sports 2', 'tvasports 2', 'tva sport 2'],
    'RDS' => ['rds', 'rds 1'],
    'RDSI' => ['rds info'],
    'TSN2' ||
    'TSN3' ||
    'TSN4' ||
    'TSN5' => ['tsn ${network[3]}', network.toLowerCase()],
    'SN1' => ['sportsnet one', 'sportsnet 1'],
    'SNE' => ['sportsnet east'],
    'SNW' => ['sportsnet west'],
    'SN' => ['sportsnet', 'sportsnet east'],
    _ => [network.toLowerCase()],
  };

  Future<void> _load() async {
    try {
      final json = jsonDecode(
        await (await _file()).readAsString(),
      ) as Map<String, dynamic>;
      final chosen = (json['channels'] as Map).cast<String, String>();
      final games = [
        for (final g in json['games'] as List)
          Game.fromJson(g as Map<String, dynamic>),
      ];
      _chosen = {...chosen};
      _games = games;
      _refreshedAt = DateTime.fromMillisecondsSinceEpoch(json['at'] as int);
    } on Object {
      // Absent ou abîmé : on repart à vide.
    }
  }

  Future<void> _save() async {
    try {
      final file = await _file();
      final partial = File('${file.path}.tmp');
      await partial.writeAsString(
        jsonEncode({
          'at': (_refreshedAt ?? DateTime(2000)).millisecondsSinceEpoch,
          'channels': _chosen,
          'games': _games,
        }),
      );
      await partial.rename(file.path);
    } on Object {
      // On redemandera l'horaire à la prochaine ouverture.
    }
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _http.close();
    super.dispose();
  }
}
