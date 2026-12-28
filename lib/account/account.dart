import '../lang.dart';

import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../sync/sync_code.dart';
import 'account_server.dart';

/// La session, avec les autres secrets de l'appareil.
class AccountMemory {
  const AccountMemory([this._storage = const FlutterSecureStorage()]);

  static const _name = 'compte';

  final FlutterSecureStorage _storage;

  Future<String?> load() => _storage.read(key: _name);
  Future<void> save(String? text) => text == null
      ? _storage.delete(key: _name)
      : _storage.write(key: _name, value: text);
}

/// Le compte Trivue : une adresse courriel. Il est facultatif, et fait suivre
/// l'achat et « Ma liste » d'un appareil à l'autre.
class Account extends ChangeNotifier {
  Account({AccountServer? server, this._memory = const AccountMemory()})
    : _server = server ?? AccountServer();

  final AccountServer _server;
  final AccountMemory _memory;

  /// Le code reçu par courriel, tel que tapé : 6 à 8 chiffres.
  static final _digits = RegExp(r'^\d{6,8}$');
  static final _address = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$');

  /// Appelé à chaque connexion ou déconnexion. `null` : plus de compte.
  Future<void> Function(String? id) onChanged = (_) async {};

  String? _id;
  String? _refresh;
  bool _disposed = false;

  String? get id => _id;
  String? email;

  Future<void> start() async {
    try {
      if (jsonDecode(await _memory.load() ?? 'null') case {
        'id': final String id,
        'courriel': final String address,
        'jeton': final String refresh,
      }) {
        _id = id;
        _refresh = refresh;
        email = address;
      }
    } on Exception {
      // Illisible : comme si l'appareil n'était pas connecté.
    }
    if (_id == null) return;
    _notify();
    await onChanged(_id);
  }

  /// Envoie un code à [address]. Rend l'erreur.
  Future<String?> sendCode(String address) async {
    if (!_address.hasMatch(address.trim())) {
      return tr(
        'Écris ton adresse courriel au complet.',
        'Enter your full email address.',
      );
    }
    return _try(() => _server.sendCode(address.trim()));
  }

  /// Ouvre le compte de [address], neuf ou non. Rend l'erreur.
  Future<String?> signIn(String address, String code) async {
    final digits = code.replaceAll(RegExp(r'\s'), '');
    if (!_digits.hasMatch(digits)) {
      return tr(
        'Entre le code reçu par courriel.',
        'Enter the code you received by email.',
      );
    }
    return _try(() async {
      await _keep(await _server.verify(address.trim(), digits));
      _notify();
      await onChanged(_id);
    });
  }

  Future<void> signOut() async {
    final refresh = _refresh;
    await _forget();
    if (refresh == null) return;
    try {
      await _server.signOut((await _server.renew(refresh)).access);
    } on AccountException {
      // Déjà sans valeur.
    }
  }

  /// Efface le compte du service. Rend l'erreur.
  Future<String?> erase() => _try(() async {
    await _server.erase(await _access());
    await _forget();
  });

  /// Le code de synchro commun au compte. `null` si le service ne répond pas.
  Future<String?> syncCode(String? mine) async {
    try {
      return await _server.syncCode(
        await _access(),
        mine ?? SyncCode.create().text,
      );
    } on AccountException {
      return null;
    }
  }

  Future<String> _access() async {
    final refresh = _refresh;
    if (refresh == null) {
      throw AccountException(tr('Connecte-toi d’abord.', 'Sign in first.'));
    }
    try {
      final session = await _server.renew(refresh);
      await _keep(session);
      return session.access;
    } on AccountException catch (e) {
      if (e.signedOut) await _forget();
      rethrow;
    }
  }

  Future<void> _keep(AccountSession session) async {
    _id = session.id;
    _refresh = session.refresh;
    email = session.email;
    await _memory.save(
      jsonEncode({
        'id': session.id,
        'courriel': session.email,
        'jeton': session.refresh,
      }),
    );
  }

  Future<void> _forget() async {
    _id = _refresh = email = null;
    await _memory.save(null);
    _notify();
    await onChanged(null);
  }

  Future<String?> _try(Future<void> Function() work) async {
    try {
      await work();
      return null;
    } on AccountException catch (e) {
      return e.message;
    } on Exception {
      return tr(
        'Impossible de garder le compte sur cet appareil.',
        'The account couldn’t be saved on this device.',
      );
    }
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _server.close();
    super.dispose();
  }
}
