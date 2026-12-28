import 'package:flutter/foundation.dart';

import '../xtream/client.dart';
import '../xtream/program.dart';

/// Ce qui joue en ce moment sur les chaînes de l'accueil. Un simple plus : sans
/// guide ou sans réseau, la ligne reste vide.
class NowPlaying extends ChangeNotifier {
  NowPlaying(this._client, {this._clock = DateTime.now, this._ahead = 6});

  static const _retry = Duration(minutes: 15);

  final XtreamClient _client;
  final DateTime Function() _clock;

  /// Émissions demandées par chaîne.
  final int _ahead;
  final _guides = <int, ({List<Program> programs, DateTime until})>{};
  bool _loading = false;
  bool _disposed = false;

  String? of(int streamId) {
    final now = _clock();
    return _guides[streamId]?.programs
        .where((p) => !now.isBefore(p.start) && now.isBefore(p.end))
        .firstOrNull
        ?.title;
  }

  /// La prochaine émission, ou celle en cours, dont le titre convient.
  ({int streamId, Program program})? next(bool Function(String title) wanted) {
    final now = _clock();
    ({int streamId, Program program})? found;
    for (final MapEntry(key: streamId, value: guide) in _guides.entries) {
      for (final program in guide.programs) {
        if (!now.isBefore(program.end) || !wanted(program.title)) continue;
        if (found == null || program.start.isBefore(found.program.start)) {
          found = (streamId: streamId, program: program);
        }
      }
    }
    return found;
  }

  /// Demande les guides qui manquent, un à la fois, tant que [wanted] le permet.
  Future<void> refresh(Iterable<int> ids, bool Function() wanted) async {
    if (_loading) return;
    _loading = true;
    try {
      for (final id in ids.toList()) {
        final now = _clock();
        if (_guides[id]?.until.isAfter(now) ?? false) continue;
        if (_disposed || !wanted()) return;
        var programs = const <Program>[];
        try {
          programs = await _client.shortGuide(id, limit: _ahead);
        } on Exception {
          // On réessaiera plus tard.
        }
        final last = programs.lastOrNull?.end;
        final soon = now.add(_retry);
        _guides[id] = (
          programs: programs,
          until: last != null && last.isAfter(soon) ? last : soon,
        );
        if (_disposed) return;
        notifyListeners();
      }
    } finally {
      _loading = false;
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
