import '../lang.dart';

import 'dart:async';

import 'package:flutter/foundation.dart';

import 'journal.dart';
import 'live_relay.dart';
import 'playback_session.dart';
import 'quality_policy.dart';
import 'relay.dart';
import 'reserve_policy.dart';

/// Joue une chaîne, en passant d'une version à l'autre selon la connexion.
///
/// Une bascule coupe l'image une seconde ou deux, sans rien sauter : l'ancienne
/// version joue ce qui lui reste
/// en réserve pendant que la nouvelle s'accumule dans le relais. L'abonnement
/// ne permet souvent qu'une connexion, donc l'ancienne se ferme d'abord.
class LivePlayer extends ChangeNotifier {
  LivePlayer({
    required Uri source,
    required this.output,
    this.showVideo = true,
    this.policy = const ReservePolicy(),
    QualityPolicy? quality,
    this.onEvent,
  }) : _versions = [source],
       _quality = quality ?? QualityPolicy();

  static const _stableSeconds = 60;

  /// Réserve sous laquelle l'ancienne version laisse la place, en secondes.
  static const _handover = 2;

  /// Le temps que le fournisseur constate la fermeture de l'ancienne connexion.
  static const _releaseDelay = Duration(milliseconds: 500);

  /// Une version qui n'a rien donné après ce délai est jugée, en secondes.
  static const _silence = 10;

  /// Un essai de remontée est jugé après ce délai, en secondes.
  static const _trial = 15;

  final bool showVideo;

  /// Reçoit de quoi remplir le journal.
  final void Function(String message)? onEvent;
  final ReservePolicy policy;
  final QualityPolicy _quality;
  VideoOutput output;

  /// Adresses, de la meilleure version à la plus légère. Elles contiennent les
  /// identifiants : ne jamais les afficher.
  List<Uri> _versions;
  int _current = 0;

  /// Meilleure version permise à la bascule : celle que l'usager a choisie.
  int _ceiling = 0;

  bool automatic = true;
  PlaybackSession? session;
  bool failed = false;
  bool paused = false;
  int maxBytes = 0;

  /// Bascules automatiques depuis le début.
  int switches = 0;
  int _pastFreezes = 0;
  int _seenFreezes = 0;
  int _seenReconnections = 0;
  int _chipFailures = 0;
  DateTime? _lastTick;

  LiveRelay? _next;
  int _nextIndex = 0;
  bool _nextRefused = false;

  /// Versions que le fournisseur refuse.
  final _refused = <int>{};
  final _nextClock = Stopwatch();
  bool _preparing = false;
  int _opening = 0;
  bool _disposed = false;

  /// Version jouée.
  int get current => _current;

  int get freezes => _pastFreezes + (session?.freezes ?? 0);

  /// Fait connaître les autres versions; [current] est celle qui joue déjà.
  void setVersions(List<Uri> versions, int current) {
    _versions = versions;
    _current = _ceiling = current;
    _refused.clear();
    _notify();
  }

  Future<void> open(int maxBytes) {
    this.maxBytes = maxBytes;
    return _play(null);
  }

  /// Libère tout, par exemple quand l'appli passe en arrière-plan.
  void close() {
    _opening++;
    _dropNext();
    _pastFreezes += session?.freezes ?? 0;
    session?.dispose();
    session = null;
    _notify();
  }

  /// L'usager choisit une version. [automatic] permet d'en redescendre.
  void choose(int index, {required bool automatic}) {
    this.automatic = automatic;
    _ceiling = index;
    if (index == _current && _next == null) return _notify();
    _current = index;
    _quality.moved(QualityMove.stay);
    unawaited(_play(null));
  }

  void togglePause() {
    paused = !paused;
    unawaited(paused ? session?.player.pause() : session?.player.play());
    _notify();
  }

  /// Voir [PlaybackSession.redrawn].
  void redrawn(double position) =>
      unawaited(session?.redrawn(position, paused: paused));

  static Future<LiveRelay> _relay(
    Uri source, {
    void Function(RelayStatus status, int? httpCode)? onStatus,
  }) {
    // Seul l'iPhone change de rendu en route, pour la petite fenêtre.
    final replays = defaultTargetPlatform == TargetPlatform.iOS;
    return onStatus == null
        ? LiveRelay.start(source, replays: replays)
        : LiveRelay.start(source, onStatus: onStatus, replays: replays);
  }

  void toggleOutput() {
    _chipFailures = 0;
    output = output == VideoOutput.standard
        ? VideoOutput.direct
        : VideoOutput.standard;
    unawaited(_play(null));
  }

  Future<void> _play(LiveRelay? received) async {
    close();
    final opening = _opening;
    final source = _versions[_current];
    final next = session = PlaybackSession(
      openRelay: () async => received ?? await _relay(source),
      maxBytes: maxBytes,
      output: output,
      policy: policy,
      showVideo: showVideo,
    );
    _seenFreezes = _seenReconnections = 0;
    _lastTick = null;
    failed = paused = false;
    next.addListener(() {
      // Pas dans la foulée : on ne peut pas fermer la session pendant qu'elle
      // avertit ses écouteurs.
      scheduleMicrotask(() {
        if (!_disposed && identical(next, session)) _watch(next);
      });
    });
    _notify();
    try {
      await next.start();
    } on Object {
      if (_disposed || opening != _opening) return;
      failed = true;
      _notify();
    }
  }

  void _watch(PlaybackSession session) {
    if (session.undecodable) return _recover(session);
    if (!session.started || paused) return;
    // La session avertit aussi pour autre chose que ses mesures.
    final now = DateTime.now();
    final last = _lastTick;
    if (last != null && now.difference(last).inMilliseconds < 800) return;
    _lastTick = now;
    final froze = session.freezes > _seenFreezes;
    _seenFreezes = session.freezes;
    if (froze) {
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
    if (session.reconnections > _seenReconnections) {
      _seenReconnections = session.reconnections;
      onEvent?.call(
        tr(
          'Flux coupé puis rouvert, '
              '${session.stats.reserve.round()} s en réserve.',
          'Stream lost, then reopened, ${session.stats.reserve.round()} s buffered.',
        ),
      );
    }
    if (_next != null || _preparing) return _watchNext(session);
    if (!automatic) return;
    switch (_quality.tick(reserve: session.stats.reserve, froze: froze)) {
      case QualityMove.down:
        _tryFrom(_current + 1, 1);
      case QualityMove.up:
        _tryFrom(_current - 1, -1);
      case QualityMove.stay:
    }
  }

  void _tryFrom(int index, int step) {
    while (_refused.contains(index)) {
      index += step;
    }
    if (index >= _ceiling && index < _versions.length) {
      unawaited(_prepare(index));
    }
  }

  /// Ferme l'ancienne connexion et commence à recevoir l'autre version.
  Future<void> _prepare(int index) async {
    _preparing = true;
    final opening = _opening;
    session?.stopReceiving();
    _dropNext();
    await Future<void>.delayed(_releaseDelay);
    _nextRefused = false;
    final relay = await _relay(
      _versions[index],
      onStatus: (status, _) {
        if (status == RelayStatus.refused) _nextRefused = true;
      },
    );
    _preparing = false;
    if (_disposed || opening != _opening) return relay.close();
    relay.receiveAhead(maxBytes ~/ 2);
    _next = relay;
    _nextIndex = index;
    _nextClock
      ..reset()
      ..start();
    _notify();
  }

  void _watchNext(PlaybackSession session) {
    final next = _next;
    if (next == null) return;
    final elapsed = _nextClock.elapsed.inSeconds;
    final up = _nextIndex < _current;
    if (up && elapsed >= _trial && next.receivedSeconds < elapsed * 0.85) {
      // La connexion ne suit pas : on reste où on était.
      _quality.upFailed();
      onEvent?.call(
        tr(
          'Remontée annulée : connexion encore trop lente.',
          'Upgrade cancelled: the connection is still too slow.',
        ),
      );
      unawaited(_prepare(_current));
      return;
    }
    if (session.stats.reserve > _handover &&
        !session.waiting &&
        !next.aheadIsFull) {
      return;
    }
    if (next.receivedSeconds == 0) {
      if (elapsed < _silence) return;
      if (_nextRefused && _nextIndex != _current) {
        _refused.add(_nextIndex);
        onEvent?.call(
          tr(
            'Une autre qualité est refusée par le fournisseur.',
            'The provider refused another quality.',
          ),
        );
        unawaited(_play(null));
        return;
      }
    }
    _next = null;
    if (_nextIndex != _current) {
      _quality.moved(up ? QualityMove.up : QualityMove.down);
      switches++;
      _current = _nextIndex;
    } else {
      _quality.moved(QualityMove.stay);
    }
    unawaited(_play(next));
  }

  /// Une panne passagère de la puce : on rouvre la chaîne telle quelle. Si la
  /// puce n'y arrive pas, ou retombe aussitôt, on passe à l'affichage standard.
  void _recover(PlaybackSession session) {
    if (session.decodedSeconds >= _stableSeconds) _chipFailures = 0;
    _chipFailures++;
    if (session.decodedSeconds > 0 && _chipFailures < 2) {
      unawaited(_play(null));
    } else {
      toggleOutput();
    }
  }

  void _dropNext() {
    unawaited(_next?.close());
    _next = null;
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    close();
    super.dispose();
  }
}
