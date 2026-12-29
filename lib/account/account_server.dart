import '../lang.dart';

import 'dart:convert';

import 'package:http/http.dart' as http;

import '../sync/sync_server.dart';

typedef AccountSession = ({
  String id,
  String email,
  String access,
  String refresh,
});

class AccountException implements Exception {
  const AccountException(this.message, {this.signedOut = false});

  final String message;

  /// La session ne vaut plus rien : compte effacé ou déconnecté ailleurs.
  final bool signedOut;
}

/// Le service de comptes de Supabase. Pas de mot de passe : un code à usage
/// unique arrive par courriel.
class AccountServer {
  AccountServer({
    http.Client? httpClient,
    this._base = supabaseUrl,
    this._key = supabaseKey,
  }) : _http = httpClient ?? http.Client();

  static const _timeout = Duration(seconds: 20);
  static String get _silent => tr(
    'Le service de comptes est injoignable. Vérifie la connexion.',
    'The account service can’t be reached. Check your connection.',
  );

  final http.Client _http;
  final String _base;
  final String _key;

  late final _functions = SyncServer(httpClient: _http, url: _base, key: _key);

  Future<void> sendCode(String email) async {
    final (status, _) = await _post('otp', {
      'email': email,
      'create_user': true,
    });
    if (status == 429) {
      throw AccountException(
        tr(
          'Trop de codes demandés. Attends une minute, puis réessaie.',
          'Too many codes requested. Wait a minute, then try again.',
        ),
      );
    }
    if (status == 400 || status == 422) {
      throw AccountException(
        tr(
          'Cette adresse courriel n’est pas acceptée.',
          'This email address isn’t accepted.',
        ),
      );
    }
    if (status ~/ 100 != 2) throw _unwell(status);
  }

  Future<AccountSession> verify(String email, String code) async {
    final (status, json) = await _post('verify', {
      'type': 'email',
      'email': email,
      'token': code,
    });
    if (status == 429) {
      throw AccountException(
        tr(
          'Trop d’essais. Attends quelques minutes.',
          'Too many attempts. Wait a few minutes.',
        ),
      );
    }
    if (status ~/ 100 == 4) {
      throw AccountException(
        tr(
          'Ce code n’est pas bon, ou il est trop vieux.',
          'This code is wrong or has expired.',
        ),
      );
    }
    return _session(status, json);
  }

  Future<AccountSession> renew(String refresh) async {
    final (status, json) = await _post('token?grant_type=refresh_token', {
      'refresh_token': refresh,
    });
    if (status == 400 || status == 401 || status == 403) {
      throw AccountException(
        tr(
          'Connecte-toi de nouveau à ton compte Trivue.',
          'Sign in to your Trivue account again.',
        ),
        signedOut: true,
      );
    }
    return _session(status, json);
  }

  Future<void> signOut(String access) async {
    try {
      await _post('logout?scope=local', const {}, access: access);
    } on AccountException {
      // La session oubliée ici expirera toute seule.
    }
  }

  /// Le code de synchro du compte; le premier appareil y dépose le sien.
  Future<String> syncCode(String access, String mine) async {
    final code = await _call('trivue_compte', {'p_code': mine}, access);
    if (code is String) return code;
    throw AccountException(
      tr(
        'Réponse inattendue du service de comptes.',
        'Unexpected answer from the account service.',
      ),
    );
  }

  Future<void> erase(String access) =>
      _call('trivue_supprimer_compte', const {}, access);

  Future<Object?> _call(
    String function,
    Map<String, Object?> body,
    String access,
  ) async {
    try {
      return await _functions.call(function, body, session: access);
    } on SyncException {
      throw AccountException(_silent);
    }
  }

  static AccountSession _session(int status, Object? json) {
    if (status ~/ 100 != 2) throw _unwell(status);
    if (json case {
      'access_token': final String access,
      'refresh_token': final String refresh,
      'user': {'id': final String id, 'email': final String email},
    }) {
      return (id: id, email: email, access: access, refresh: refresh);
    }
    throw AccountException(
      tr(
        'Réponse inattendue du service de comptes.',
        'Unexpected answer from the account service.',
      ),
    );
  }

  static AccountException _unwell(int status) => AccountException(
    tr(
      'Le service de comptes ne répond pas bien ($status).',
      'The account service isn’t working properly ($status).',
    ),
  );

  Future<(int, Object?)> _post(
    String path,
    Map<String, Object?> body, {
    String? access,
  }) async {
    try {
      final response = await _http
          .post(
            Uri.parse('$_base/auth/v1/$path'),
            headers: {
              'apikey': _key,
              'Content-Type': 'application/json',
              if (access != null) 'Authorization': 'Bearer $access',
            },
            body: jsonEncode(body),
          )
          .timeout(_timeout);
      final text = utf8.decode(response.bodyBytes);
      Object? json;
      try {
        json = text.isEmpty ? null : jsonDecode(text);
      } on FormatException {
        // Une page d'erreur : le code suffit.
      }
      return (response.statusCode, json);
    } on Exception {
      throw AccountException(_silent);
    }
  }

  void close() => _http.close();
}
