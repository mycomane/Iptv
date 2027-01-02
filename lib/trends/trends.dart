import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

import '../vod/models.dart';
import 'trend.dart';
import 'trend_window.dart';

typedef _Ranking = ({DateTime at, Map<TitleKind, List<Trend>> titles});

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

/// Films et séries populaires selon TMDB, sur la période choisie. Sans clé, rien.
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
  static const _maxDayAge = Duration(hours: 4);
  static const _retry = Duration(minutes: 15);

  /// Beaucoup de titres ne sont pas offerts : on en demande bien plus qu'une
  /// rangée.
  static const _pages = 5;

  final http.Client _http;
  final Future<File> Function() _file;
  final TrendsKey _store;
  final DateTime Function()? _clock;

  /// Un classement par période, demandé seulement quand on la regarde.
  final _rankings = <TrendWindow, _Ranking>{};
  final _tried = <TrendWindow, DateTime>{};
  TrendWindow _window = TrendWindow.week;
  String? _key;
  Future<void> _writing = Future.value();
  bool _read = false;
  bool _busy = false;
  bool _disposed = false;

  bool get enabled => _key != null;

  TrendWindow get window => _window;

  /// Rien à montrer encore, mais la réponse s'en vient.
  bool get loading => enabled && _busy && !_rankings.containsKey(_window);

  /// Du plus populaire au moins populaire.
  List<Trend> of(TitleKind kind) =>
      _rankings[_window]?.titles[kind] ?? const [];

  void choose(TrendWindow window) {
    if (window == _window) return;
    _window = window;
    // L'usager attend : on redemande même après un échec récent.
    _tried.remove(window);
    unawaited(refreshIfOld());
    _notify();
    unawaited(_save());
  }

  DateTime get _now => _clock?.call() ?? DateTime.now();

  static Future<File> _onDevice() async =>
      File('${(await getApplicationSupportDirectory()).path}/trends.json');

  Future<void> refreshIfOld() async {
    if (_busy) return;
    _busy = true;
    var asked = false;
    try {
      if (!_read) {
        _key = await _store.load();
        if (enabled) await _load();
        _read = true;
        _notify();
      }
      TrendWindow window;
      do {
        window = _window;
        if (!_mustAsk(window)) continue;
        asked = true;
        try {
          await _refresh(_key!, window);
        } on Exception {
          // On garde le dernier classement, et on réessaiera.
        }
        // Une autre période a été choisie pendant ce temps.
      } while (window != _window && !_disposed);
    } on Exception {
      // Clé illisible : on réessaiera.
    } finally {
      _busy = false;
      if (asked) _notify();
    }
  }

  /// Vrai une fois : l'essai est noté.
  bool _mustAsk(TrendWindow window) {
    bool recent(DateTime? at, Duration age) =>
        at != null && _now.difference(at) < age;
    if (_key == null ||
        recent(
          _rankings[window]?.at,
          window == TrendWindow.day ? _maxDayAge : _maxAge,
        ) ||
        recent(_tried[window], _retry)) {
      return false;
    }
    _tried[window] = _now;
    return true;
  }

  /// Essaie [key] et la garde si TMDB l'accepte. Sinon, dit pourquoi.
  Future<String?> use(String key) async {
    if (!RegExp(r'^[0-9a-fA-F]{32}$').hasMatch(key)) {
      return 'La clé a 32 caractères : des chiffres et des lettres de a à f.';
    }
    try {
      final response = await _get(
        key,
        TitleKind.movie,
        TrendWindow.week,
        'fr-CA',
        1,
      );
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
    _rankings.clear();
    _tried.clear();
    await refreshIfOld();
    return null;
  }

  /// Oublie la clé et le classement.
  Future<void> forget() async {
    await _store.save(null);
    _key = null;
    _rankings.clear();
    _tried.clear();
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

  Future<void> _refresh(String key, TrendWindow window) async {
    final titles = <TitleKind, List<Trend>>{};
    for (final kind in TitleKind.values) {
      final found = <int, Trend>{};
      for (var page = 1; page <= _pages; page++) {
        // Les fournisseurs écrivent les titres en français ou en anglais.
        final both = await Future.wait([
          _trends(key, kind, window, 'fr-CA', page),
          _trends(key, kind, window, 'en-US', page),
        ]);
        for (final trend in both.expand((list) => list)) {
          found[trend.id] = found[trend.id]?.withNamesOf(trend) ?? trend;
        }
      }
      if (found.isEmpty) return;
      titles[kind] = [...found.values];
    }
    if (_disposed || _key != key) return;
    _rankings[window] = (at: _now, titles: titles);
    await _save();
  }

  Future<List<Trend>> _trends(
    String key,
    TitleKind kind,
    TrendWindow window,
    String language,
    int page,
  ) async {
    final response = await _get(key, kind, window, language, page);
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
    TrendWindow window,
    String language,
    int page,
  ) {
    final movie = kind == TitleKind.movie;
    final type = movie ? 'movie' : 'tv';
    final query = {'language': language, 'page': '$page'};
    if (window != TrendWindow.month) {
      return _send(key, 'trending/$type/${window.name}', query);
    }
    // TMDB ne classe que par jour et par semaine. Pour le mois : les plus
    // populaires de ce qui est sorti, ou passé à la télé, depuis trente jours.
    String date(DateTime at) => at.toIso8601String().substring(0, 10);
    final from = date(_now.subtract(Duration(days: window.days)));
    final to = date(_now);
    return _send(key, 'discover/$type', {
      ...query,
      'sort_by': 'popularity.desc',
      'include_adult': 'false',
      if (movie) ...{
        'release_date.gte': from,
        'release_date.lte': to,
        // En salle ou en ligne.
        'with_release_type': '3|4',
      } else ...{
        'air_date.gte': from,
        'air_date.lte': to,
        // Nouvelles, feuilletons quotidiens et causeries : toujours en ondes.
        'without_genres': '10763,10766,10767',
      },
    });
  }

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
      _window =
          TrendWindow.values.asNameMap()[json['window']] ?? TrendWindow.week;
      // Avant la 0.22, le fichier ne contenait que le classement de la semaine.
      final all = json['rankings'] ?? {TrendWindow.week.name: json};
      for (final window in TrendWindow.values) {
        final ranking = (all as Map<String, dynamic>)[window.name];
        if (ranking is! Map<String, dynamic>) continue;
        _rankings[window] = (
          at: DateTime.fromMillisecondsSinceEpoch(ranking['at'] as int),
          titles: {
            for (final kind in TitleKind.values)
              kind: [
                for (final t in ranking[kind.name] as List)
                  Trend.fromJson(t as Map<String, dynamic>),
              ],
          },
        );
      }
    } on Object {
      // Absent ou abîmé : on redemande.
    }
  }

  /// Attend la fin des écritures.
  @visibleForTesting
  Future<void> flush() => _writing;

  /// Une écriture à la fois, dans l'ordre.
  Future<void> _save() => _writing = _writing.then((_) => _write());

  Future<void> _write() async {
    try {
      final file = await _file();
      final partial = File('${file.path}.tmp');
      await partial.writeAsString(
        jsonEncode({
          'window': _window.name,
          'rankings': {
            for (final MapEntry(key: window, value: ranking)
                in _rankings.entries)
              window.name: {
                'at': ranking.at.millisecondsSinceEpoch,
                for (final kind in TitleKind.values)
                  kind.name: ranking.titles[kind] ?? const <Trend>[],
              },
          },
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
