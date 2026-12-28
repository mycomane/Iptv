import '../lang.dart';

import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

typedef JournalEntry = ({DateTime at, String channel, String message});

/// Gels, coupures et bascules, du plus ancien au plus récent, gardés d'une
/// ouverture à l'autre. Jamais d'adresse de flux ici : elle contient les
/// identifiants.
class Journal extends ChangeNotifier {
  Journal({Future<File> Function()? file}) : _file = file ?? _onDevice {
    _writing = _load();
  }

  static final instance = Journal();
  static const _limit = 300;

  final Future<File> Function() _file;
  final List<JournalEntry> _entries = [];
  late Future<void> _writing;

  List<JournalEntry> get entries => List.unmodifiable(_entries);

  static Future<File> _onDevice() async =>
      File('${(await getApplicationSupportDirectory()).path}/journal.json');

  void add(String channel, String message) {
    _entries.add((at: DateTime.now(), channel: channel, message: message));
    if (_entries.length > _limit) _entries.removeAt(0);
    _writing = _writing.then((_) => _save());
    notifyListeners();
  }

  /// Attend la fin des écritures.
  Future<void> flush() => _writing;

  Future<void> _load() async {
    try {
      final rows = jsonDecode(await (await _file()).readAsString()) as List;
      _entries.insertAll(0, [
        for (final row in rows.cast<Map<String, dynamic>>())
          (
            at: DateTime.fromMillisecondsSinceEpoch(row['at'] as int),
            channel: row['channel'] as String,
            message: row['message'] as String,
          ),
      ]);
      notifyListeners();
    } on Object {
      // Absent ou abîmé : on repart à vide.
    }
  }

  Future<void> _save() async {
    try {
      final file = await _file();
      final partial = File('${file.path}.tmp');
      await partial.writeAsString(
        jsonEncode([
          for (final e in _entries)
            {
              'at': e.at.millisecondsSinceEpoch,
              'channel': e.channel,
              'message': e.message,
            },
        ]),
      );
      await partial.rename(file.path);
    } on Object {
      // Le journal ne doit jamais gêner la lecture.
    }
  }
}

/// Explique un gel par ce qui arrivait juste avant.
String freezeCause({
  required double receivedMbps,
  required double streamMbps,
  int? refusedCode,
}) {
  if (refusedCode != null) {
    return tr(
      'Gel : le fournisseur refuse la connexion (code $refusedCode).',
      'Freeze: the provider refused the connection (code $refusedCode).',
    );
  }
  final received = receivedMbps.toStringAsFixed(1);
  final stream = streamMbps.toStringAsFixed(1);
  if (receivedMbps < 0.3 || receivedMbps < streamMbps * 0.1) {
    return tr(
      'Gel : plus rien reçu, coupure plus longue que la réserve.',
      'Freeze: nothing received, the outage outlasted the buffer.',
    );
  }
  if (receivedMbps < streamMbps) {
    return tr(
      'Gel : débit trop faible, $received Mb/s reçus pour $stream requis.',
      'Freeze: connection too slow, $received Mbps received, $stream needed.',
    );
  }
  return tr(
    'Gel malgré un débit suffisant ($received Mb/s pour $stream) : '
        'flux irrégulier, ou problème de l’appli.',
    'Freeze despite enough speed ($received Mbps for $stream): uneven stream, or a problem in the app.',
  );
}
