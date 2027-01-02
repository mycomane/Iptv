import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import '../catalog/catalog.dart';
import '../catalog/channel_name.dart';
import '../trends/trend_window.dart';
import '../xtream/models.dart';

class _Watched {
  _Watched(this.channel, this.at, this.minutes);

  LiveChannel channel;
  DateTime at;

  /// Par jour, « 2027-01-01 ».
  final Map<String, int> minutes;
}

/// Les chaînes regardées sur cet appareil : quand, et combien de minutes par
/// jour. Personne ne publie la popularité des chaînes; les plus regardées sont
/// donc celles de l'usager. Rien ne sort d'ici.
class ChannelHistory extends ChangeNotifier {
  ChannelHistory({Future<File> Function()? file, this._clock})
    : _file = file ?? _onDevice {
    _writing = _load();
  }

  static final instance = ChannelHistory();

  static const _limit = 200;
  static const _keptDays = 31;

  final Future<File> Function() _file;
  final DateTime Function()? _clock;

  /// Par nom : les numéros changent avec le fournisseur.
  final _channels = <String, _Watched>{};
  late Future<void> _writing;

  /// La période des plus regardées.
  TrendWindow window = TrendWindow.week;

  DateTime get _now => _clock?.call() ?? DateTime.now();

  bool get isEmpty => _channels.isEmpty;

  static Future<File> _onDevice() async =>
      File('${(await getApplicationSupportDirectory()).path}/channels.json');

  void choose(TrendWindow chosen) {
    window = chosen;
    notifyListeners();
  }

  /// La chaîne vient de s'ouvrir.
  void opened(LiveChannel channel) => _note(channel, 0);

  /// Une minute de plus devant la chaîne.
  void watched(LiveChannel channel) => _note(channel, 1);

  void forget(LiveChannel channel) {
    if (_channels.remove(channel.name) != null) _changed();
  }

  /// De la dernière regardée à la plus ancienne.
  List<({LiveChannel channel, DateTime at})> recent({int limit = 20}) => [
    for (final w in _sorted((a, b) => b.at.compareTo(a.at)).take(limit))
      (channel: w.channel, at: w.at),
  ];

  /// De la plus regardée à la moins regardée, sur la période choisie.
  List<({LiveChannel channel, Duration time})> most({int limit = 20}) {
    final now = _now;
    final days = {
      for (var i = 0; i < window.days; i++)
        _day(DateTime(now.year, now.month, now.day - i)),
    };
    final totals = {
      for (final w in _channels.values)
        w: w.minutes.entries
            .where((e) => days.contains(e.key))
            .fold(0, (sum, e) => sum + e.value),
    };
    return [
      for (final w in _sorted((a, b) {
        final byTime = totals[b]!.compareTo(totals[a]!);
        return byTime != 0 ? byTime : b.at.compareTo(a.at);
      }).where((w) => totals[w]! > 0).take(limit))
        (channel: w.channel, time: Duration(minutes: totals[w]!)),
    ];
  }

  /// La même chaîne dans la liste actuelle, même après un changement de
  /// fournisseur.
  static Future<LiveChannel?> locate(
    Catalog catalog,
    LiveChannel channel,
  ) async {
    final same = await catalog.byStreamId(channel.streamId);
    for (final found in same) {
      if (found.channel.name == channel.name) return found.channel;
    }
    final named = await catalog.byBaseName(
      ChannelName.parse(channel.name).base,
    );
    for (final found in named) {
      if (found.channel.name == channel.name) return found.channel;
    }
    return named.firstOrNull?.channel;
  }

  @visibleForTesting
  void clear() => _channels.clear();

  /// Attend la fin des écritures.
  Future<void> flush() => _writing;

  List<_Watched> _sorted(int Function(_Watched, _Watched) order) =>
      _channels.values.toList()..sort(order);

  static String _day(DateTime at) => at.toIso8601String().substring(0, 10);

  void _note(LiveChannel channel, int minutes) {
    final now = _now;
    final entry = _channels.putIfAbsent(
      channel.name,
      () => _Watched(channel, now, {}),
    );
    entry
      ..channel = channel
      ..at = now;
    if (minutes > 0) {
      entry.minutes.update(
        _day(now),
        (m) => m + minutes,
        ifAbsent: () => minutes,
      );
    }
    final oldest = _day(
      DateTime(now.year, now.month, now.day - _keptDays + 1),
    );
    for (final w in _channels.values) {
      w.minutes.removeWhere((day, _) => day.compareTo(oldest) < 0);
    }
    if (_channels.length > _limit) {
      _channels.remove(
        _sorted((a, b) => a.at.compareTo(b.at)).first.channel.name,
      );
    }
    _changed();
  }

  void _changed() {
    _writing = _writing.then((_) => _save());
    notifyListeners();
  }

  Future<void> _load() async {
    try {
      final rows = jsonDecode(await (await _file()).readAsString()) as List;
      for (final row in rows.cast<Map<String, dynamic>>()) {
        final channel = LiveChannel(
          streamId: row['id'] as int,
          name: row['name'] as String,
          categoryId: row['category'] as String?,
          logo: row['logo'] as String?,
          epgChannelId: row['epg'] as String?,
        );
        _channels.putIfAbsent(
          channel.name,
          () => _Watched(
            channel,
            DateTime.fromMillisecondsSinceEpoch(row['at'] as int),
            Map<String, int>.from(row['minutes'] as Map),
          ),
        );
      }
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
          for (final w in _channels.values)
            {
              'id': w.channel.streamId,
              'name': w.channel.name,
              'category': w.channel.categoryId,
              'logo': w.channel.logo,
              'epg': w.channel.epgChannelId,
              'at': w.at.millisecondsSinceEpoch,
              'minutes': w.minutes,
            },
        ]),
      );
      await partial.rename(file.path);
    } on Object {
      // L'historique ne doit jamais gêner la lecture.
    }
  }
}
