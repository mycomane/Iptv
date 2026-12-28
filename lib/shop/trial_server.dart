import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';

import '../sync/sync_server.dart';

/// L'essai sur Android, tenu par notre service : réinstaller l'appli ne le
/// recommence pas. Le service ne reçoit qu'une empreinte de l'appareil.
class TrialServer {
  TrialServer({SyncServer? server, Future<String?> Function()? device})
    : _server = server ?? SyncServer(),
      _device = device ?? _androidId;

  static Future<String?> _androidId() =>
      const MethodChannel('iptv/device').invokeMethod<String>('id');

  final SyncServer _server;
  final Future<String?> Function() _device;

  /// Début de l'essai de cet appareil, ou `null`. Avec [begin], le commence.
  Future<DateTime?> started({bool begin = false}) async {
    final id = await _device();
    if (id == null) return null;
    final at = await _server.call('trivue_essai', {
      'p_appareil': '${sha256.convert(utf8.encode('trivue:essai:$id'))}',
      'p_commencer': begin,
    });
    return at is int ? DateTime.fromMillisecondsSinceEpoch(at) : null;
  }
}
