import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart' as hash;
import 'package:cryptography/cryptography.dart';

/// Le code que deux appareils partagent. Tout en découle : le jeton qui ouvre
/// le carnet sur le serveur, et la clé qui chiffre son contenu. Le serveur ne
/// voit jamais le code ni la clé.
class SyncCode {
  SyncCode._(this._symbols);

  factory SyncCode.create() {
    final random = Random.secure();
    return SyncCode._(
      [for (var i = 0; i < _length; i++) _alphabet[random.nextInt(32)]].join(),
    );
  }

  /// `null` si ce n'est pas un code. Minuscules, espaces et tirets acceptés.
  static SyncCode? parse(String text) {
    final symbols = text
        .toUpperCase()
        .replaceAll(RegExp(r'[\s–—-]'), '')
        .replaceAll('O', '0')
        .replaceAll(RegExp('[IL]'), '1');
    return symbols.length == _length &&
            symbols.split('').every(_alphabet.contains)
        ? SyncCode._(symbols)
        : null;
  }

  /// Sans I, L, O ni U : faciles à confondre. 20 signes font 100 bits.
  static const _alphabet = '0123456789ABCDEFGHJKMNPQRSTVWXYZ';
  static const _length = 20;
  static final _aes = AesGcm.with256bits();

  final String _symbols;

  /// Par groupes de quatre, pour le recopier.
  late final String text = [
    for (var i = 0; i < _length; i += 4) _symbols.substring(i, i + 4),
  ].join('-');

  late final String token = '${_derive('jeton')}';
  late final _names = hash.Hmac(hash.sha256, _derive('noms').bytes);
  late final _key = SecretKey(_derive('contenu').bytes);

  hash.Digest _derive(String use) => hash.Hmac(
    hash.sha256,
    utf8.encode(_symbols),
  ).convert(utf8.encode('trivue:$use'));

  /// Nom illisible, mais le même sur tous les appareils reliés.
  String nameOf(String key) => '${_names.convert(utf8.encode(key))}';

  Future<String> seal(String name, String text) async => base64Encode(
    (await _aes.encrypt(
      utf8.encode(text),
      secretKey: _key,
      aad: utf8.encode(name),
    )).concatenation(),
  );

  /// `null` si la note n'a pas été écrite avec ce code.
  Future<String?> open(String name, String sealed) async {
    try {
      return utf8.decode(
        await _aes.decrypt(
          SecretBox.fromConcatenation(
            base64Decode(sealed),
            nonceLength: 12,
            macLength: 16,
          ),
          secretKey: _key,
          aad: utf8.encode(name),
        ),
      );
    } on Object {
      return null;
    }
  }
}
