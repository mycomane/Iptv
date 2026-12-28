import '../lang.dart';

import 'dart:async';
import 'dart:convert';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import '../vod/models.dart';
import 'models.dart';
import 'program.dart';

/// Erreur à montrer telle quelle. Le message ne contient jamais l'adresse de
/// la requête, puisqu'elle porte le nom d'utilisateur et le mot de passe.
class XtreamException implements Exception {
  const XtreamException(this.message);

  final String message;

  @override
  String toString() => message;
}

class XtreamClient {
  XtreamClient(this.profile, {http.Client? httpClient})
    : _http = httpClient ?? http.Client();

  static const _timeout = Duration(seconds: 20);

  /// La liste complète pèse plusieurs Mo, et la connexion peut faiblir.
  static const _listTimeout = Duration(minutes: 5);

  final XtreamProfile profile;
  final http.Client _http;

  void close() => _http.close();

  Future<XtreamAccount> account() async {
    final json = _decode(await _call({}, _timeout));
    final info = json is Map<String, dynamic> ? json['user_info'] : null;
    if (info is! Map<String, dynamic>) {
      throw XtreamException(
        tr(
          'Ce serveur ne répond pas comme un serveur Xtream.',
          'This server doesn’t answer like an Xtream server.',
        ),
      );
    }
    if (asInt(info['auth']) == 0) {
      throw XtreamException(
        tr(
          'Utilisateur ou mot de passe refusé.',
          'Username or password refused.',
        ),
      );
    }
    return XtreamAccount.fromJson(info);
  }

  Future<List<LiveCategory>> liveCategories() =>
      _list({'action': 'get_live_categories'}, LiveCategory.fromJson);

  /// Toutes les chaînes, toutes catégories confondues.
  Future<List<LiveChannel>> liveChannels() =>
      _list({'action': 'get_live_streams'}, LiveChannel.fromJson);

  Future<List<LiveCategory>> titleCategories(TitleKind kind) => _list({
    'action': kind == TitleKind.movie
        ? 'get_vod_categories'
        : 'get_series_categories',
  }, LiveCategory.fromJson);

  /// Tous les films, ou toutes les séries.
  Future<List<VodTitle>> titles(TitleKind kind) => kind == TitleKind.movie
      ? _list({'action': 'get_vod_streams'}, VodTitle.movie)
      : _list({'action': 'get_series'}, VodTitle.series);

  Future<TitleInfo> movieInfo(int id) async => TitleInfo.fromJson(
    _decode(await _call({'action': 'get_vod_info', 'vod_id': '$id'}, _timeout)),
  );

  /// Fiche telle que reçue, à lire avec [SeriesDetails.fromJson].
  Future<Object?> seriesSheet(int id) async => _decode(
    await _call({'action': 'get_series_info', 'series_id': '$id'}, _timeout),
  );

  /// Les prochaines émissions d'une chaîne.
  Future<List<Program>> shortGuide(int streamId, {int limit = 6}) async {
    final json = _decode(
      await _call({
        'action': 'get_short_epg',
        'stream_id': '$streamId',
        'limit': '$limit',
      }, _timeout),
    );
    final list = json is Map<String, dynamic> ? json['epg_listings'] : null;
    return [
      if (list is List)
        for (final item in list.whereType<Map<String, dynamic>>())
          ?Program.fromJson(item),
    ];
  }

  /// Contient les identifiants : ne jamais l'afficher ni la journaliser.
  Uri movieUri(VodTitle movie) => _uri([
    'movie',
    profile.username,
    profile.password,
    '${movie.id}.${movie.extension ?? 'mp4'}',
  ]);

  /// Contient les identifiants : ne jamais l'afficher ni la journaliser.
  Uri episodeUri(Episode episode) => _uri([
    'series',
    profile.username,
    profile.password,
    '${episode.id}.${episode.extension ?? 'mp4'}',
  ]);

  /// Contient les identifiants : ne jamais l'afficher ni la journaliser.
  Uri liveStreamUri(LiveChannel channel) => _uri([
    'live',
    profile.username,
    profile.password,
    '${channel.streamId}.ts',
  ]);

  Uri _uri(List<String> segments, [Map<String, String>? query]) =>
      profile.server.replace(
        pathSegments: [
          ...profile.server.pathSegments.where((s) => s.isNotEmpty),
          ...segments,
        ],
        queryParameters: query,
      );

  Future<List<T>> _list<T>(
    Map<String, String> query,
    T? Function(Map<String, dynamic>) parse,
  ) async {
    final body = await _call(query, _listTimeout);
    // Des dizaines de milliers d'entrées : l'interface figerait.
    return _parseAside(body, parse);
  }

  // Statique : la fonction envoyée à l'isolat ne doit pas emporter le client.
  static Future<List<T>> _parseAside<T>(
    Uint8List body,
    T? Function(Map<String, dynamic>) parse,
  ) => Isolate.run(() {
    final json = _decode(body);
    if (json is! List) {
      throw XtreamException(
        tr(
          'Le serveur a envoyé une liste illisible.',
          'The server sent an unreadable list.',
        ),
      );
    }
    return [
      for (final item in json.whereType<Map<String, dynamic>>()) ?parse(item),
    ];
  });

  static Object? _decode(Uint8List body) {
    try {
      // Souvent servi sans charset : `response.body` lirait du latin-1.
      return jsonDecode(utf8.decode(body, allowMalformed: true));
    } on FormatException {
      throw XtreamException(
        tr(
          'Le serveur a envoyé une réponse illisible.',
          'The server sent an unreadable answer.',
        ),
      );
    }
  }

  Future<Uint8List> _call(Map<String, String> query, Duration timeout) async {
    final uri = _uri(
      ['player_api.php'],
      {'username': profile.username, 'password': profile.password, ...query},
    );
    final http.Response response;
    try {
      response = await _http.get(uri).timeout(timeout);
    } on TimeoutException {
      throw XtreamException(
        tr(
          'Le serveur met trop de temps à répondre.',
          'The server is taking too long to answer.',
        ),
      );
    } on Exception {
      throw XtreamException(
        tr(
          'Serveur injoignable. Vérifie l’adresse et la connexion Internet.',
          'Server can’t be reached. Check the address and your Internet connection.',
        ),
      );
    }
    if (response.statusCode == 401 || response.statusCode == 403) {
      throw XtreamException(
        tr(
          'Accès refusé par le serveur (erreur ${response.statusCode}).',
          'Access refused by the server (error ${response.statusCode}).',
        ),
      );
    }
    if (response.statusCode != 200) {
      throw XtreamException(
        tr(
          'Erreur ${response.statusCode} du serveur.',
          'Server error ${response.statusCode}.',
        ),
      );
    }
    return response.bodyBytes;
  }
}
