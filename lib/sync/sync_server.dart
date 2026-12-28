import '../lang.dart';

import 'dart:convert';

import 'package:http/http.dart' as http;

/// Adresse et clé publique du projet Supabase. La clé est faite pour être dans
/// l'appli : elle n'ouvre que les deux fonctions de supabase/synchro.sql.
const supabaseUrl = 'https://eeynpicqgfenyqjtdfcr.supabase.co';
const supabaseKey = 'sb_publishable_RS29tiQOU_Db3WrDlXQHYQ_cnJERB54';

class SyncException implements Exception {
  const SyncException(this.message);

  final String message;
}

typedef SealedNote = ({String name, String body, int at});
typedef SyncAnswer = ({List<SealedNote> notes, bool more, int seen});

/// Le carnet partagé, vu de l'appareil.
class SyncServer {
  SyncServer({
    http.Client? httpClient,
    String url = supabaseUrl,
    String key = supabaseKey,
  }) : _http = httpClient ?? http.Client(),
       _base = url,
       _apiKey = key;

  static const _timeout = Duration(seconds: 20);

  /// Notes déposées à la fois, au plus.
  static const batch = 100;

  final http.Client _http;
  final String _base;
  final String _apiKey;

  bool get configured => _base.isNotEmpty;

  /// Rend `null` si le carnet n'existe pas.
  Future<SyncAnswer?> sync(
    String token, {
    required int since,
    List<SealedNote> notes = const [],
    bool create = false,
  }) async {
    final json = await call('trivue_sync', {
      'p_token': token,
      'p_since': since,
      'p_notes': [
        for (final n in notes) {'name': n.name, 'body': n.body, 'at': n.at},
      ],
      'p_create': create,
    });
    if (json case {'unknown': true}) return null;
    if (json case {
      'notes': final List<Object?> list,
      'more': final bool more,
      'seq': final int seen,
    }) {
      return (
        notes: [
          for (final item in list)
            if (item case {
              'name': final String name,
              'body': final String body,
              'at': final int at,
            })
              (name: name, body: body, at: at),
        ],
        more: more,
        seen: seen,
      );
    }
    throw SyncException(
      tr(
        'Réponse inattendue du service de synchro.',
        'Unexpected answer from the sync service.',
      ),
    );
  }

  Future<void> erase(String token) =>
      call('trivue_effacer', {'p_token': token});

  /// Appelle une fonction du service. [session] : jeton du compte Trivue.
  Future<Object?> call(
    String function,
    Map<String, Object?> body, {
    String? session,
  }) async {
    final http.Response response;
    try {
      response = await _http
          .post(
            Uri.parse('$_base/rest/v1/rpc/$function'),
            headers: {
              'apikey': _apiKey,
              'Content-Type': 'application/json',
              if (session != null) 'Authorization': 'Bearer $session',
            },
            body: jsonEncode(body),
          )
          .timeout(_timeout);
    } on Exception {
      throw SyncException(
        tr(
          'Le service de synchro est injoignable. Je réessaierai.',
          'The sync service can’t be reached. It will be tried again.',
        ),
      );
    }
    if (response.statusCode ~/ 100 != 2) {
      throw SyncException(
        tr(
          'Le service de synchro ne répond pas bien '
              '(code ${response.statusCode}). Je réessaierai.',
          'The sync service isn’t working properly (code ${response.statusCode}). It will be tried again.',
        ),
      );
    }
    final text = utf8.decode(response.bodyBytes);
    try {
      return text.isEmpty ? null : jsonDecode(text);
    } on FormatException {
      throw SyncException(
        tr(
          'Réponse inattendue du service de synchro.',
          'Unexpected answer from the sync service.',
        ),
      );
    }
  }

  void close() => _http.close();
}
