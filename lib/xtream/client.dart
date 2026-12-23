import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import 'models.dart';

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

  final XtreamProfile profile;
  final http.Client _http;

  void close() => _http.close();

  Future<XtreamAccount> account() async {
    final json = await _call({});
    final info = json is Map<String, dynamic> ? json['user_info'] : null;
    if (info is! Map<String, dynamic>) {
      throw const XtreamException(
        'Ce serveur ne répond pas comme un serveur Xtream.',
      );
    }
    if (asInt(info['auth']) == 0) {
      throw const XtreamException('Utilisateur ou mot de passe refusé.');
    }
    return XtreamAccount.fromJson(info);
  }

  Future<List<LiveCategory>> liveCategories() =>
      _list({'action': 'get_live_categories'}, LiveCategory.fromJson);

  Future<List<LiveChannel>> liveChannels(LiveCategory category) => _list({
    'action': 'get_live_streams',
    'category_id': category.id,
  }, LiveChannel.fromJson);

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
    final json = await _call(query);
    if (json is! List) {
      throw const XtreamException('Le serveur a envoyé une liste illisible.');
    }
    return [
      for (final item in json.whereType<Map<String, dynamic>>()) ?parse(item),
    ];
  }

  Future<Object?> _call(Map<String, String> query) async {
    final uri = _uri(
      ['player_api.php'],
      {'username': profile.username, 'password': profile.password, ...query},
    );
    final http.Response response;
    try {
      response = await _http.get(uri).timeout(_timeout);
    } on TimeoutException {
      throw const XtreamException('Le serveur met trop de temps à répondre.');
    } on Exception {
      throw const XtreamException(
        'Serveur injoignable. Vérifie l’adresse et la connexion Internet.',
      );
    }
    if (response.statusCode == 401 || response.statusCode == 403) {
      throw XtreamException(
        'Accès refusé par le serveur (erreur ${response.statusCode}).',
      );
    }
    if (response.statusCode != 200) {
      throw XtreamException('Erreur ${response.statusCode} du serveur.');
    }
    try {
      // Souvent servi sans charset : `response.body` lirait du latin-1.
      return jsonDecode(utf8.decode(response.bodyBytes, allowMalformed: true));
    } on FormatException {
      throw const XtreamException('Le serveur a envoyé une réponse illisible.');
    }
  }
}
