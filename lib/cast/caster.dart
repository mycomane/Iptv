import '../lang.dart';

import 'dart:async';
import 'dart:io';

import '../playback/live_relay.dart';
import '../playback/relay.dart';
import 'cast_control.dart';
import 'cast_devices.dart';
import 'cast_server.dart';
import 'cast_target.dart';
import 'ts_segmenter.dart';

/// Une version de la chaîne. L'adresse contient les identifiants : ne jamais
/// l'afficher ni l'envoyer à la télé.
typedef CastSource = ({Uri uri, String label});

/// Envoie une chaîne à une télé : reçoit le flux, le découpe et le sert.
class Caster extends CastControl {
  Caster({this.host = wifiAddress, this.awake, this.onEvent});

  /// Adresse de l'appareil vue par la télé.
  final Future<String?> Function() host;
  final Future<void> Function(bool on)? awake;

  /// Reçoit de quoi remplir le journal.
  final void Function(String message)? onEvent;

  /// Le temps que le fournisseur constate la fermeture de l'ancienne connexion.
  static const _releaseDelay = Duration(milliseconds: 700);
  static const _patience = Duration(seconds: 75);

  CastTarget? target;
  @override
  CastState state = CastState.waiting;

  /// Pourquoi ça n'a pas marché.
  @override
  String? error;

  /// Ce qui est envoyé, et comment la télé le prend.
  @override
  String get diagnosis => [
    if (format.isNotEmpty) format,
    _progress,
    if (_restarts > 0) tr('$_restarts gels', '$_restarts freezes'),
    ?_lastDiagnosis,
    if (_lastDiagnosis == null) ?target?.detail,
  ].where((s) => s.isNotEmpty).join('\n');

  String get _progress => switch (_server?.progress) {
    null => '',
    final p => [
      tr(
        'Morceaux pris ${p.taken} sur ${p.listed}',
        'Chunks taken ${p.taken} of ${p.listed}',
      ),
      tr(
        'télé ${p.tv.round()} Mb/s pour ${p.video.toStringAsFixed(1)}',
        'TV ${p.tv.round()} Mbps for ${p.video.toStringAsFixed(1)}',
      ),
      tr('liste lue ${p.lists} fois', 'list read ${p.lists} times'),
      tr('trous de la chaîne : ${p.gaps}', 'channel gaps: ${p.gaps}'),
      if (p.open) tr('départ ouvert', 'open start'),
    ].join(' · '),
  };

  /// Format de la chaîne, lu avant l'envoi.
  String format = '';
  String? _lastDiagnosis;
  int _restarts = 0;

  /// Depuis quand l'image est figée sur la télé.
  Stopwatch? _frozen;

  /// Version envoyée.
  String? label;
  RelayStatus? _relayStatus;
  int? _httpCode;
  Timer? _second;
  LiveRelay? _relay;
  CastServer? _server;
  int _run = 0;

  /// La télé a reçu l'adresse.
  bool _loaded = false;

  @override
  bool get active => target != null;

  @override
  String get message {
    final name = target?.name ?? tr('la télé', 'the TV');
    if (error case final error?) return error;
    return switch (state) {
      CastState.playing => tr(
        'Sur $name\nEn réserve : ${_server?.reserve.round() ?? 0} s',
        'On $name\nBuffered: ${_server?.reserve.round() ?? 0} s',
      ),
      CastState.paused => tr('En pause sur $name', 'Paused on $name'),
      _ when _relayStatus == RelayStatus.refused => tr(
        'Le fournisseur refuse la connexion (erreur $_httpCode).\n'
            'Ton abonnement est peut-être déjà utilisé sur un autre appareil, '
            'ou ton VPN vient de changer. Nouvel essai…',
        'Your provider refused the connection (error $_httpCode).\nYour subscription may already be in use on another device, or your VPN just changed. Trying again…',
      ),
      _ when _relayStatus == RelayStatus.interrupted => tr(
        'Connexion coupée. Nouvel essai…',
        'Connection lost. Trying again…',
      ),
      _ when _server != null && !_loaded =>
        tr(
              'Mise en réserve : ${_server!.reserve.round()} s '
                  'sur ${CastServer.enough.round()}',
              'Buffering: ${_server!.reserve.round()} s '
                  'of ${CastServer.enough.round()}',
            ) +
            (target!.showsMusic
                ? tr(
                    '\nLa télé montre une note de musique en attendant : c’est normal.',
                    '\nThe TV shows a music note in the meantime: that’s normal.',
                  )
                : ''),
      _ => tr(
        'Préparation de l’image pour $name…',
        'Preparing the picture for $name…',
      ),
    };
  }

  /// [sources] va de la version voulue à la plus légère. Fermer le lecteur
  /// avant : l'abonnement n'a souvent qu'une connexion.
  Future<void> start(
    CastTarget target,
    List<CastSource> sources,
    String title,
  ) async {
    await _close();
    final run = ++_run;
    bool active() => run == _run;
    this.target = target;
    state = CastState.waiting;
    error = _relayStatus = _httpCode = null;
    _loaded = false;
    _lastDiagnosis = null;
    _restarts = 0;
    _frozen = null;
    notifyListeners();
    _second = Timer.periodic(
      const Duration(seconds: 1),
      (_) => notifyListeners(),
    );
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
    for (final source in sources) {
      await Future<void>.delayed(_releaseDelay);
      if (!active()) return;
      label = source.label;
      final relay = await LiveRelay.start(
        source.uri,
        onStatus: (status, httpCode) {
          if (!active()) return;
          // Un nouvel essai n'efface pas la cause affichée.
          if (status == RelayStatus.connecting) return;
          _relayStatus = status;
          _httpCode = httpCode;
          notifyListeners();
        },
      );
      if (!active()) return relay.close();
      _relay = relay;
      final server = await CastServer.start(relay.uri, address);
      if (!active()) return server.close();
      _server = server;
      final TsVideo video;
      try {
        video = await server.ready.timeout(_patience);
      } on TimeoutException {
        if (active()) {
          _fail(
            tr(
              'La chaîne ne répond pas. Réessaie dans un moment.',
              'The channel isn’t responding. Try again in a moment.',
            ),
          );
        }
        return;
      }
      if (!active()) return;
      if (video != TsVideo.h264) {
        await _release();
        continue;
      }
      target.onState = (state) {
        if (!active()) return;
        if (state == CastState.failed) {
          return _fail(
            tr(
              '${target.name} n’a pas pu lire cette chaîne.',
              '${target.name} couldn’t play this channel.',
            ),
          );
        }
        if (state == CastState.waiting && this.state == CastState.playing) {
          _restarts++;
          _frozen = Stopwatch()..start();
          onEvent?.call('${_freeze(server.reserve)}\n$diagnosis');
        }
        if (state == CastState.playing) {
          if (_frozen?.elapsedMilliseconds case final ms?) {
            final seconds = (ms / 1000).toStringAsFixed(1);
            onEvent?.call(
              tr(
                'La télé est repartie après $seconds s.',
                'The TV resumed after $seconds s.',
              ),
            );
          }
          _frozen = null;
        }
        this.state = state;
        server.held = state == CastState.paused;
        if (state == CastState.ended) {
          onEvent?.call(
            '${tr('La télé a arrêté.', 'The TV stopped.')}\n$diagnosis',
          );
          unawaited(stop());
        } else {
          notifyListeners();
        }
      };
      _loaded = true;
      return target.load(server.uri, title);
    }
    if (active()) {
      _fail(
        tr(
          'Cette chaîne est dans un format que la télé ne lit pas (HEVC).',
          'This channel uses a format the TV can’t play (HEVC).',
        ),
      );
    }
  }

  /// Dit de quel côté chercher : avant l'iPhone, ou entre lui et la télé.
  String _freeze(double reserve) {
    final seconds = reserve.round();
    if (seconds > 0) {
      return tr(
        'Gel sur la télé avec $seconds s en réserve : Wi-Fi de la maison, ou la télé.',
        'Freeze on the TV with $seconds s buffered: home Wi-Fi, or the TV.',
      );
    }
    return _relayStatus == RelayStatus.refused
        ? tr(
            'Gel sur la télé : le fournisseur refuse la connexion (code $_httpCode).',
            'Freeze on the TV: the provider refused the connection (code $_httpCode).',
          )
        : tr(
            'Gel sur la télé : réserve vide, le fournisseur ou Internet ne suit pas.',
            'Freeze on the TV: buffer empty, the provider or the Internet can’t keep up.',
          );
  }

  @override
  void togglePause() {
    if (state == CastState.paused) {
      target?.play();
    } else {
      target?.pause();
    }
  }

  void _fail(String message) {
    error = message;
    _second?.cancel();
    _lastDiagnosis = [_progress, ?target?.detail].join('\n');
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
    final (server, relay) = (_server, _relay);
    _server = null;
    _relay = null;
    await server?.close();
    await relay?.close();
  }

  static Future<String?> wifiAddress() async {
    final all = await NetworkInterface.list(type: InternetAddressType.IPv4);
    // `en0` est le Wi-Fi de l'iPhone.
    final wifi = all.where((i) => i.name == 'en0').firstOrNull;
    return wifi?.addresses.firstOrNull?.address;
  }

  @override
  void notifyListeners() {
    if (!_disposed) super.notifyListeners();
  }

  bool _disposed = false;

  @override
  void dispose() {
    _run++;
    unawaited(_close());
    _disposed = true;
    super.dispose();
  }

  static Caster onDevice({void Function(String message)? onEvent}) => Caster(
    awake: (on) => CastDevices.instance.stayAwake(on),
    onEvent: onEvent,
  );
}
