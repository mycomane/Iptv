import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

import '../vod/models.dart';
import 'trend.dart';

/// La clé TMDB, avec les autres secrets de l'appareil.
class TrendsKey {
  const TrendsKey([this._storage = const FlutterSecureStorage()]);

  static const _name = 'tmdb_key';

  final FlutterSecureStorage _storage;

  Future<String?> load() => _storage.read(key: _name);

  Future<void> save(String? key) => key == null
      ? _storage.delete(key: _name)
      : _storage.write(key: _name, value: key);
}

/// Films et séries populaires cette semaine, selon TMDB. Sans clé, rien.
class Trends extends ChangeNotifier {
  Trends({
    http.Client? httpClient,
    Future<File> Function()? file,
    this._store = const TrendsKey(),
    this._clock,
  }) : _http = httpClient ?? http.Client(),
       _file = file ?? _onDevice;

  static const _timeout = Duration(seconds: 20);
  static const _maxAge = Duration(hours: 12);
  static const _retry = Duration(minutes: 15);

  /// Beaucoup de titres ne sont pas offerts : on en demande bien plus qu'une
  /// rangée.
  static const _pages = 5;

  final http.Client _http;
  final Future<File> Function() _file;
  final TrendsKey _store;
  final DateTime Function()? _clock;
  Map<TitleKind, List<Trend>> _titles = const {};
  String? _key;
  DateTime? _refreshedAt;
  DateTime? _triedAt;
  bool _read = false;
  bool _busy = false;
  bool _disposed = false;

  bool get enabled => _key != null;

  /// Du plus populaire au moins populaire.
  List<Trend> of(TitleKind kind) => _titles[kind] ?? const [];

  DateTime get _now => _clock?.call() ?? DateTime.now();

  static Future<File> _onDevice() async =>
      File('${(await getApplicationSupportDirectory()).path}/trends.json');

  Future<void> refreshIfOld() async {
    if (_busy) return;
    _busy = true;
    try {
      if (!_read) {
        _key = await _store.load();
        if (enabled) await _load();
        _read = true;
        _notify();
      }
      bool recent(DateTime? at, Duration age) =>
          at != null && _now.difference(at) < age;
      final key = _key;
      if (key == null ||
          recent(_refreshedAt, _maxAge) ||
          recent(_triedAt, _retry)) {
        return;
      }
      _triedAt = _now;
      await _refresh(key);
    } on Exception {
      // On garde le dernier classement, et on réessaiera.
    } finally {
      _busy = false;
    }
  }

  /// Essaie [key] et la garde si TMDB l'accepte. Sinon, dit pourquoi.
  Future<String?> use(String key) async {
    if (!RegExp(r'^[0-9a-fA-F]{32}$').hasMatch(key)) {
      return 'La clé a 32 caractères : des chiffres et des lettres de a à f.';
    }
    try {
      final response = await _get(key, TitleKind.movie, 'fr-CA', 1);
      if (response.statusCode == 401) return 'TMDB refuse cette clé.';
      if (response.statusCode != 200) {
        return 'TMDB ne répond pas bien (code ${response.statusCode}).';
      }
    } on Exception {
      return 'TMDB est injoignable. Vérifie la connexion.';
    }
    try {
      await _store.save(key);
    } on Exception {
      return 'Impossible d’enregistrer la clé sur cet appareil.';
    }
    _key = key;
    _refreshedAt = _triedAt = null;
    await refreshIfOld();
    return null;
  }

  /// Oublie la clé et le classement.
  Future<void> forget() async {
    await _store.save(null);
    _key = _refreshedAt = null;
    _titles = const {};
    await _save();
    _notify();
  }

  /// Une autre question à TMDB. `null` sans clé ou sans réponse.
  Future<Object?> ask(String path, Map<String, String> query) async {
    final key = _key;
    if (key == null) return null;
    try {
      final response = await _send(key, path, query);
      return response.statusCode == 200
          ? jsonDecode(utf8.decode(response.bodyBytes))
          : null;
    } on Exception {
      return null;
    }
  }

  Future<void> _refresh(String key) async {
    final titles = <TitleKind, List<Trend>>{};
    for (final kind in TitleKind.values) {
      final found = <int, Trend>{};
      for (var page = 1; page <= _pages; page++) {
        // Les fournisseurs écrivent les titres en français ou en anglais.
        final both = await Future.wait([
          _trends(key, kind, 'fr-CA', page),
          _trends(key, kind, 'en-US', page),
        ]);
        for (final trend in both.expand((list) => list)) {
          found[trend.id] = found[trend.id]?.withNamesOf(trend) ?? trend;
        }
      }
      if (found.isEmpty) return;
      titles[kind] = [...found.values];
    }
    if (_disposed || _key != key) return;
    _titles = titles;
    _refreshedAt = _now;
    await _save();
    _notify();
  }

  Future<List<Trend>> _trends(
    String key,
    TitleKind kind,
    String language,
    int page,
  ) async {
    final response = await _get(key, kind, language, page);
    if (response.statusCode != 200) {
      throw HttpException('TMDB ${response.statusCode}');
    }
    final json = jsonDecode(utf8.decode(response.bodyBytes));
    final list = json is Map<String, dynamic> ? json['results'] : null;
    return [
      if (list is List)
        for (final item in list.whereType<Map<String, dynamic>>())
          ?Trend.fromTmdb(item),
    ];
  }

  Future<http.Response> _get(
    String key,
    TitleKind kind,
    String language,
    int page,
  ) => _send(key, 'trending/${kind == TitleKind.movie ? 'movie' : 'tv'}/week', {
    'language': language,
    'page': '$page',
  });

  Future<http.Response> _send(
    String key,
    String path,
    Map<String, String> query,
  ) => _http
      .get(
        Uri.https('api.themoviedb.org', '/3/$path', {'api_key': key, ...query}),
      )
      .timeout(_timeout);

  Future<void> _load() async {
    try {
      final json = jsonDecode(
        await (await _file()).readAsString(),
      ) as Map<String, dynamic>;
      _titles = {
        for (final kind in TitleKind.values)
          kind: [
            for (final t in json[kind.name] as List)
              Trend.fromJson(t as Map<String, dynamic>),
          ],
      };
      _refreshedAt = DateTime.fromMillisecondsSinceEpoch(json['at'] as int);
    } on Object {
      // Absent ou abîmé : on redemande.
    }
  }

  Future<void> _save() async {
    try {
      final file = await _file();
      final partial = File('${file.path}.tmp');
      await partial.writeAsString(
        jsonEncode({
          'at': (_refreshedAt ?? DateTime(2000)).millisecondsSinceEpoch,
          for (final kind in TitleKind.values) kind.name: of(kind),
        }),
      );
      await partial.rename(file.path);
    } on Object {
      // On redemandera le classement à la prochaine ouverture.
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
