import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../xtream/models.dart';

/// Le profil et, à part, son mot de passe : Keychain sur iPhone, Android
/// Keystore sur la télé.
class ProfileStore {
  const ProfileStore([this._storage = const FlutterSecureStorage()]);

  static const _profileKey = 'xtream_profile';
  static const _passwordKey = 'xtream_password';

  final FlutterSecureStorage _storage;

  Future<XtreamProfile?> load() async {
    final json = await _storage.read(key: _profileKey);
    final password = await _storage.read(key: _passwordKey);
    if (json == null || password == null) return null;
    final data = jsonDecode(json) as Map<String, dynamic>;
    return XtreamProfile(
      name: data['name'] as String,
      server: Uri.parse(data['server'] as String),
      username: data['username'] as String,
      password: password,
    );
  }

  Future<void> save(XtreamProfile profile) async {
    await _storage.write(key: _passwordKey, value: profile.password);
    await _storage.write(
      key: _profileKey,
      value: jsonEncode({
        'name': profile.name,
        'server': profile.server.toString(),
        'username': profile.username,
      }),
    );
  }
}
