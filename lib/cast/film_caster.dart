import 'dart:async';

import '../lang.dart';
import '../playback/file_relay.dart';
import '../playback/relay.dart';
import 'cast_control.dart';
import 'cast_devices.dart';
import 'cast_target.dart';
import 'caster.dart';
import 'film_feed.dart';
import 'mkv.dart';
import 'sound_mixer.dart';

/// Envoie un film ou un épisode à une télé. L'iPhone le reçoit du fournisseur,
/// avec sa seule connexion, et le sert à la télé sur le Wi-Fi.
class FilmCaster extends CastControl {
  FilmCaster({
    this.host = Caster.wifiAddress,
    this.awake,
    this.onEvent,
    this.onFinished,
    this.mixer,
  });

  final Future<String?> Function() host;
  final Future<void> Function(bool on)? awake;
  final void Function(String message)? onEvent;
  final void Function()? onFinished;
  final SoundMixer? mixer;

  /// Le temps que le fournisseur oublie la connexion du lecteur.
  static const _releaseDelay = Duration(seconds: 1);
  static const _patience = Duration(seconds: 40);

  @override
  CastState state = CastState.waiting;
  @override
  String? error;
  CastTarget? target;
  FileRelay? _relay;
  FilmFeed? _feed;
  Timer? _second;
  RelayStatus? _status;
  int? _httpCode;
  int _run = 0;
  int _freezes = 0;
  String _title = '';
  late Future<void> Function() _restart;

  /// La télé montre l'image : [position] veut dire quelque chose.
  bool started = false;
  bool _disposed = false;
  double _length = 0;
  double _position = 0;

  @override
  bool get active => target != null;

  @override
  Duration get position => _duration(_position);
  @override
  Duration get duration => _duration(_length);

  static Duration _duration(double seconds) =>
      Duration(milliseconds: (seconds * 1000).round());

  @override
  String get message {
    final name = target?.name ?? tr('la télé', 'the TV');
    if (error case final error?) return error;
    return switch (state) {
      CastState.playing => tr('Sur $name', 'On $name'),
      CastState.paused => tr('En pause sur $name', 'Paused on $name'),
      _ when _status == RelayStatus.refused => tr(
        'Le fournisseur refuse la connexion (erreur $_httpCode).\n'
            'Ton abonnement est peut-être déjà utilisé sur un autre appareil. '
            'Nouvel essai…',
        'Your provider refused the connection (error $_httpCode).\n'
            'Your subscription may already be in use on another device. '
            'Trying again…',
      ),
      _ when _status == RelayStatus.interrupted => tr(
        'Connexion coupée. Nouvel essai…',
        'Connection lost. Trying again…',
      ),
      _ => tr(
        'Préparation de l’image pour $name…',
        'Preparing the picture for $name…',
      ),
    };
  }

  @override
  String get diagnosis => _lastDiagnosis ?? _diagnosis;

  /// Gardé après un échec : le film est déjà fermé.
  String? _lastDiagnosis;

  String get _diagnosis => [
    if (_feed case final feed?)
      tr(
        'Morceaux pris ${feed.taken} sur ${feed.count} · '
            '${feed.reserve.round()} s d’avance',
        'Chunks taken ${feed.taken} of ${feed.count} · '
            '${feed.reserve.round()} s ahead',
      ),
    if (!started) ...[
      ?_feed?.format,
      if (target case final t? when t.model.isNotEmpty) t.model,
    ],
    if (_freezes > 0) tr('gels : $_freezes', 'freezes: $_freezes'),
    ?target?.detail,
  ].join('\n');

  /// [audio] est le rang de la piste choisie. Fermer le lecteur avant :
  /// l'abonnement n'a souvent qu'une connexion.
  Future<void> start(
    CastTarget target,
    Uri source,
    String title, {
    required Duration from,
    required Duration length,
    int audio = 0,
  }) async {
    final run = ++_run;
    bool active() => run == _run;
    _restart = () => start(
      target,
      source,
      title,
      from: _duration(_position),
      length: length,
      audio: audio,
    );
    started = false;
    // Même télé : elle reste prise pour l'épisode suivant.
    if (identical(target, this.target)) {
      _second?.cancel();
      target.onState = null;
      await _release();
    } else {
      await _close();
    }
    if (!active()) return;
    this.target = target;
    state = CastState.waiting;
    error = _status = _httpCode = _lastDiagnosis = null;
    _freezes = 0;
    _changed = _retried = false;
    _title = title;
    _position = from.inMilliseconds / 1000;
    _length = length.inMilliseconds / 1000;
    notifyListeners();
    _second = Timer.periodic(const Duration(seconds: 1), (_) {
      if (state == CastState.playing) _position = target.position;
      if (_feed != null && _length <= 0) _length = target.length;
      notifyListeners();
    });
    await awake?.call(true);
    final address = await host();
    if (!active()) return;
    if (address == null) {
      return _fail(
        tr(
          'Connecte l’iPhone au même Wi-Fi que la télé.',
          'Connect the iPhone to the same Wi-Fi as the TV.',
        ),
      );
    }
    await Future<void>.delayed(_releaseDelay);
    if (!active()) return;
    final relay = await FileRelay.start(source);
    if (!active()) return relay.close();
    _relay = relay;
    relay.onStatus = (status, httpCode) {
      if (!active() || status == RelayStatus.connecting) return;
      _status = status;
      _httpCode = httpCode;
      notifyListeners();
    };
    final FilmFeed feed;
    try {
      feed = await FilmFeed.start(
        relay.uri,
        address,
        audio: audio,
        from: _position,
        simple: target.plainSound || _simple.contains(target.name),
        quiet: target.changes,
        mixer: mixer,
      ).timeout(_patience);
    } on MkvException catch (e) {
      if (!active()) return;
      return _fail(
        tr(
          'Ce titre est dans un format que la télé ne lit pas ($e).',
          'This title uses a format the TV can’t play ($e).',
        ),
      );
    } on Exception {
      if (!active()) return;
      return _fail(
        tr(
          'Ce titre ne répond pas. Réessaie dans un moment.',
          'This title isn’t responding. Try again in a moment.',
        ),
      );
    }
    if (!active()) return feed.close();
    if (_likesOther.contains((target.name, feed.hevc)) && feed.canChange) {
      feed.change();
    }
    _feed = feed;
    if (feed.duration > 0) _length = feed.duration;
    if (target.refuses(feed.format)) {
      return _fail(
        tr(
          'Ce modèle de Chromecast ne lit pas le 4K ni le HEVC.\n'
              'Choisis une version HD de ce titre, ou une autre télé.',
          'This Chromecast model can’t play 4K or HEVC.\n'
              'Choose an HD version of this title, or another TV.',
        ),
      );
    }
    // Un Chromecast abandonne vite un morceau qui tarde.
    if (target.changes) {
      feed.patient = true;
      await feed.ready();
      if (!active()) return;
    }
    target.onState = (state) {
      if (active()) _onState(target, state);
    };
    await target.load(feed.uri, title, from: _position);
  }

  /// Télés qui ont refusé un son Dolby.
  static final _simple = <String>{};

  /// Télés qui ont refusé l'emballage habituel, puis pris l'autre; en HEVC ou non.
  static final _likesOther = <(String, bool)>{};
  bool _changed = false;

  /// Redemandé tel quel, une fois, quand la télé a manqué de temps.
  bool _retried = false;

  /// La télé refuse le film dès le départ : on le lui offre emballé comme une
  /// chaîne en direct, que tous les Chromecast lisent. En HEVC, c'est l'annonce
  /// qui change.
  Future<void> _change(CastTarget target, FilmFeed feed) async {
    final run = _run;
    final onState = target.onState;
    // Son refus arrive souvent en deux messages : le deuxième ne compte pas.
    target.onState = null;
    await Future<void>.delayed(const Duration(seconds: 2));
    if (run != _run || !identical(feed, _feed)) return;
    if (feed.canChange) {
      feed.change();
      _changed = true;
    }
    await feed.ready();
    if (run != _run) return;
    target
      ..detail = null
      ..onState = onState;
    await target.load(feed.uri, _title, from: _position);
  }

  void _onState(CastTarget target, CastState next) {
    switch (next) {
      case CastState.failed:
        // Chaque refus compte pour comprendre : le dernier cache les autres.
        if (!started) {
          onEvent?.call('${tr('Refus de la télé', 'Refused by the TV')}\n$_diagnosis');
        }
        // Son Dolby refusé, peut-être : tout reprendre avec un son converti.
        if (!started &&
            target.changes &&
            mixer != null &&
            (_feed?.dolby ?? false) &&
            _simple.add(target.name)) {
          unawaited(_restart());
          return;
        }
        if (_feed case final feed?
            when !started &&
                target.changes &&
                (feed.canChange || !_retried && target.late)) {
          _retried = !feed.canChange;
          unawaited(_change(target, feed));
          return;
        }
        return _fail(
          tr(
            '${target.name} n’a pas pu lire ce titre.',
            '${target.name} couldn’t play this title.',
          ),
        );
      case CastState.finished:
        _position = _length;
        onFinished?.call();
        return;
      case CastState.ended:
        onEvent?.call(
          '${tr('La télé a arrêté.', 'The TV stopped.')}\n$diagnosis',
        );
        unawaited(stop());
        return;
      case CastState.waiting when state == CastState.playing:
        _freezes++;
      case _:
    }
    if (next == CastState.playing) {
      started = true;
      if (_changed) _likesOther.add((target.name, _feed?.hevc ?? false));
    }
    state = next;
    notifyListeners();
  }

  @override
  void togglePause() =>
      state == CastState.paused ? target?.play() : target?.pause();

  @override
  void seekTo(Duration to) {
    final target = this.target;
    if (target == null || _feed == null || _length <= 0) return;
    // Un saut fait attendre la télé : ce n'est pas un gel.
    state = CastState.waiting;
    _position = (to.inMilliseconds / 1000).clamp(0, _length - 5);
    target.seek(_position);
    notifyListeners();
  }

  void _fail(String message) {
    error = message;
    _lastDiagnosis = _diagnosis;
    _second?.cancel();
    onEvent?.call('$message\n$diagnosis');
    unawaited(target?.stop());
    unawaited(_release());
    notifyListeners();
  }

  @override
  Future<void> stop() async {
    _run++;
    await _close();
    notifyListeners();
  }

  Future<void> _close() async {
    _second?.cancel();
    final old = target;
    target = null;
    if (old == null) return;
    old.onState = null;
    await old.stop();
    await _release();
    await awake?.call(false);
  }

  Future<void> _release() async {
    final (feed, relay) = (_feed, _relay);
    _feed = null;
    _relay = null;
    await feed?.close();
    await relay?.close();
  }

  @override
  void notifyListeners() {
    if (!_disposed) super.notifyListeners();
  }

  @override
  void dispose() {
    _run++;
    unawaited(_close());
    _disposed = true;
    super.dispose();
  }

  static FilmCaster onDevice({
    void Function(String message)? onEvent,
    void Function()? onFinished,
  }) => FilmCaster(
    awake: (on) => CastDevices.instance.stayAwake(on),
    onEvent: onEvent,
    onFinished: onFinished,
    mixer: const AppleMixer(),
  );
}
