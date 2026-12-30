import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

import '../version.dart';

/// Une version publiée. [commit] désigne le fichier exact, sans risque de
/// recevoir l'ancien par le cache de GitHub.
///
/// [file] : `tv.apk`, en 32 bits, qui s'installe sur toutes les télés, ou celui
/// du processeur s'il y en a un.
typedef Release = ({
  String version,
  String commit,
  String file,
  String sha256,
  String notes,
});

class UpdateException implements Exception {
  const UpdateException(this.message);

  final String message;
}

/// Mises à jour de la télé, à partir de la branche `tv`. Android vérifie en plus
/// que la nouvelle version porte la même signature. Sur iPhone, Apple ne le
/// permet pas.
class Updates extends ChangeNotifier {
  Updates({
    http.Client? httpClient,
    Future<Directory> Function()? folder,
    bool? supported,
    Future<String?> Function()? processor,
    this._clock,
  }) : _http = httpClient ?? http.Client(),
       _folder = folder ?? getTemporaryDirectory,
       _supported = supported ?? Platform.isAndroid,
       _processor = processor ?? _deviceProcessor;

  static const _repository = 'mycomane/Iptv';
  static const _channel = MethodChannel('iptv/device');
  static const _timeout = Duration(seconds: 20);
  static const _every = Duration(hours: 1);

  final http.Client _http;
  final Future<Directory> Function() _folder;
  final bool _supported;
  final Future<String?> Function() _processor;
  final DateTime Function()? _clock;
  DateTime? _checkedAt;
  bool _disposed = false;

  /// Plus récente que celle-ci, s'il y en a une.
  Release? available;

  DateTime get _now => _clock?.call() ?? DateTime.now();

  static Uri _raw(String revision, String file) =>
      Uri.https('raw.githubusercontent.com', '/$_repository/$revision/$file');

  static Future<String?> _deviceProcessor() =>
      _channel.invokeMethod<String>('abi');

  Future<void> checkIfOld() async {
    final last = _checkedAt;
    if (!_supported || last != null && _now.difference(last) < _every) return;
    _checkedAt = _now;
    await _clean();
    try {
      final response = await _http
          .get(_raw('tv', 'version.json'))
          .timeout(_timeout);
      if (response.statusCode != 200) return;
      final release = _parse(
        jsonDecode(utf8.decode(response.bodyBytes)),
        await _processor(),
      );
      if (release == null || _disposed) return;
      if (isNewer(release.version, appVersion)) {
        available = release;
        notifyListeners();
      }
    } on Exception {
      // Rien d'urgent : on réessaiera.
    }
  }

  static Release? _parse(Object? json, String? processor) {
    if (json is! Map<String, dynamic>) return null;
    final (version, commit, sha) = (
      json['version'],
      json['commit'],
      json['sha256'],
    );
    if (version is! String ||
        !RegExp(r'^[\d.]+$').hasMatch(version) ||
        commit is! String ||
        !RegExp(r'^[0-9a-f]{40}$').hasMatch(commit) ||
        sha is! String) {
      return null;
    }
    final files = json['files'];
    final own = files is Map<String, dynamic> ? files[processor] : null;
    return (
      version: version,
      commit: commit,
      file: own is String ? 'tv-$processor.apk' : 'tv.apk',
      sha256: own is String ? own : sha,
      notes: json['notes'] is String ? json['notes'] as String : '',
    );
  }

  @visibleForTesting
  static bool isNewer(String a, String b) {
    List<int> parts(String v) => [
      for (final p in v.split('.')) int.tryParse(p) ?? 0,
    ];
    final (x, y) = (parts(a), parts(b));
    for (var i = 0; i < x.length || i < y.length; i++) {
      final (m, n) = (i < x.length ? x[i] : 0, i < y.length ? y[i] : 0);
      if (m != n) return m > n;
    }
    return false;
  }

  /// Télécharge [release] et vérifie que le fichier est intact. Émet la part
  /// reçue, de 0 à 1. Annuler l'écoute arrête tout.
  Stream<double> download(Release release) async* {
    IOSink? sink;
    late final File file;
    try {
      file = await _file(release.version);
      await _clean(keep: file.path);
      if (await _intact(file, release)) {
        yield 1;
        return;
      }
      await file.parent.create(recursive: true);
      final response = await _http
          .send(http.Request('GET', _raw(release.commit, release.file)))
          .timeout(_timeout);
      if (response.statusCode != 200) {
        throw UpdateException('GitHub répond ${response.statusCode}.');
      }
      final total = response.contentLength ?? 0;
      var received = 0;
      sink = file.openWrite();
      await for (final bytes in response.stream.timeout(_timeout)) {
        sink.add(bytes);
        final before = received;
        received += bytes.length;
        // Écrire au rythme du disque, et ne pas redessiner à chaque paquet.
        if (received >> 20 != before >> 20) {
          await sink.flush();
          if (total > 0) yield (received / total).clamp(0, 1).toDouble();
        }
      }
      await sink.close();
      sink = null;
    } on UpdateException {
      rethrow;
    } on FileSystemException {
      throw const UpdateException('Pas assez de place sur cet appareil.');
    } on Exception {
      throw const UpdateException('Le téléchargement s’est interrompu.');
    } finally {
      unawaited(sink?.close().catchError((_) {}));
    }
    if (!await _intact(file, release)) {
      throw const UpdateException('Le fichier reçu est abîmé.');
    }
    yield 1;
  }

  /// Ouvre l'installateur d'Android, qui demande confirmation.
  Future<void> install(Release release) async {
    try {
      await _channel.invokeMethod<void>(
        'install',
        (await _file(release.version)).path,
      );
    } on PlatformException {
      throw const UpdateException('L’installateur ne s’ouvre pas.');
    }
  }

  Future<File> _file(String version) async =>
      File('${(await _folder()).path}/updates/lecteur-$version.apk');

  /// Efface les fichiers d'installation, sauf [keep] ou une version plus
  /// récente que celle-ci : les télés ont peu de place. Même sans réseau.
  Future<void> _clean({String? keep}) async {
    try {
      final folder = (await _file('')).parent;
      if (!folder.existsSync()) return;
      for (final file in folder.listSync().whereType<File>()) {
        final version = RegExp(r'lecteur-([\d.]+)\.apk$')
            .firstMatch(file.path)
            ?.group(1);
        final wanted = keep == null
            ? version != null && isNewer(version, appVersion)
            : file.path == keep;
        if (!wanted) await file.delete();
      }
    } on Exception {
      // On réessaiera.
    }
  }

  static Future<bool> _intact(File file, Release release) async {
    if (!file.existsSync()) return false;
    final digest = await sha256.bind(file.openRead()).first;
    return '$digest' == release.sha256;
  }

  @override
  void dispose() {
    _disposed = true;
    _http.close();
    super.dispose();
  }
}
