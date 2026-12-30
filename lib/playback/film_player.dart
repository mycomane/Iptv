import 'dart:async';

import 'package:flutter/foundation.dart';

import 'file_relay.dart';
import 'journal.dart';
import 'playback_session.dart';
import 'relay.dart';
import 'reserve_policy.dart';
import 'screen_rate.dart';

/// Joue un film ou un épisode, avec saut d'un endroit à l'autre.
class FilmPlayer extends ChangeNotifier {
  FilmPlayer({
    required this.output,
    this.showVideo = true,
    this.onFinished,
    this.onEvent,
  });

  /// Les touches s'enchaînent : on ne saute qu'une fois la main levée.
  static const _seekDelay = Duration(milliseconds: 500);

  final bool showVideo;
  final VoidCallback? onFinished;

  /// Reçoit de quoi remplir le journal.
  final void Function(String message)? onEvent;
  VideoOutput output;

  /// Contient les identifiants : ne jamais l'afficher.
  Uri? _source;
  int _maxBytes = 0;
  PlaybackSession? session;
  final screen = ScreenRate();
  bool failed = false;
  bool paused = false;
  int freezes = 0;
  int _chipFailures = 0;
  int _seenFreezes = 0;
  Duration _position = Duration.zero;
  Duration _duration = Duration.zero;
  Duration? _seekTarget;
  Timer? _seekTimer;
  StreamSubscription<bool>? _completed;
  int _opening = 0;
  bool _disposed = false;

  /// Position demandée, sinon position jouée.
  Duration get position => _seekTarget ?? _position;
  Duration get duration => _duration;

  /// L'image a commencé : [position] veut dire quelque chose.
  bool get started => session?.started ?? false;

  Future<void> open(Uri source, Duration startAt, int maxBytes) {
    _source = source;
    _maxBytes = maxBytes;
    _duration = Duration.zero;
    _position = startAt;
    _chipFailures = 0;
    return _play();
  }

  /// Rouvre là où on était, par exemple au retour de l'arrière-plan.
  Future<void> reopen() async {
    if (_source != null) await _play();
  }

  void close() {
    _opening++;
    _seekTimer?.cancel();
    if (_seekTarget case final target?) _position = target;
    _seekTarget = null;
    unawaited(_completed?.cancel());
    session?.dispose();
    session = null;
    _notify();
  }

  void togglePause() {
    paused = !paused;
    unawaited(paused ? session?.player.pause() : session?.player.play());
    _notify();
  }

  void seekBy(Duration step) => seekTo(position + step);

  void seekTo(Duration target) {
    if (!started) return;
    // La toute fin déclencherait l'épisode suivant.
    final last = _duration - const Duration(seconds: 5);
    _seekTarget = target < Duration.zero
        ? Duration.zero
        : _duration > Duration.zero && target > last
        ? last
        : target;
    _seekTimer?.cancel();
    _seekTimer = Timer(_seekDelay, () => unawaited(_seek()));
    _notify();
  }

  Future<void> _seek() async {
    final target = _seekTarget;
    final current = session;
    if (target == null || current == null) return;
    await current.seek(target);
    if (_disposed || current != session || _seekTarget != target) return;
    _position = target;
    _seekTarget = null;
    _notify();
  }

  void toggleOutput() {
    _chipFailures = 0;
    output = output == VideoOutput.standard
        ? VideoOutput.direct
        : VideoOutput.standard;
    unawaited(_play());
  }

  Future<void> _play() async {
    close();
    final opening = _opening;
    final source = _source!;
    final next = session = PlaybackSession(
      openRelay: () => FileRelay.start(source),
      maxBytes: _maxBytes,
      output: output,
      policy: const FilePolicy(),
      showVideo: showVideo,
    );
    _seenFreezes = 0;
    failed = paused = false;
    // Pas dans la foulée : on ne peut pas fermer la session pendant qu'elle
    // avertit ses écouteurs.
    void later(VoidCallback action) => scheduleMicrotask(() {
      if (!_disposed && identical(next, session)) action();
    });
    next.addListener(() => later(() => _watch(next)));
    _completed = next.player.stream.completed.listen((completed) {
      if (completed && next.started) later(() => onFinished?.call());
    });
    _notify();
    try {
      await next.start(startAt: _position);
    } on Object {
      if (_disposed || opening != _opening) return;
      failed = true;
      _notify();
    }
  }

  /// Voir [PlaybackSession.redrawn].
  void redrawn(double position) =>
      unawaited(session?.redrawn(position, paused: paused));

  void _watch(PlaybackSession session) {
    if (session.undecodable) return _recover(session);
    // Dès que possible : l'écran peut s'éteindre un instant.
    if (showVideo) unawaited(screen.match(session.stats.fps));
    if (!session.started) return;
    if (_seekTarget == null && !session.waiting) {
      _position = session.stats.position;
    }
    if (session.stats.duration > Duration.zero) {
      _duration = session.stats.duration;
    }
    if (session.freezes > _seenFreezes) {
      _seenFreezes = session.freezes;
      freezes++;
      onEvent?.call(
        freezeCause(
          receivedMbps: session.stats.receivedMbps,
          streamMbps: session.stats.streamMbps,
          refusedCode: session.relayStatus == RelayStatus.refused
              ? session.httpCode
              : null,
        ),
      );
    }
    _notify();
  }

  /// La puce a lâché : on rouvre une fois, puis on passe en standard. Un vieux
  /// format qu'elle ne connaît pas y va tout de suite.
  void _recover(PlaybackSession session) {
    if (session.decodedSeconds >= 60) _chipFailures = 0;
    _chipFailures++;
    if (session.decodedSeconds > 0 && _chipFailures < 2) {
      unawaited(_play());
    } else {
      toggleOutput();
    }
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    unawaited(screen.release());
    close();
    super.dispose();
  }
}
