import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';

import 'live_relay.dart';
import 'reserve_policy.dart';

/// Façon d'envoyer l'image à l'écran. À comparer sur la vraie télé en 4K.
enum VideoOutput {
  /// Rendu par le processeur graphique : le plus compatible.
  standard('Standard', null, null),

  /// Le décodeur matériel écrit directement à l'écran : le plus léger.
  direct('Direct', 'mediacodec_embed', 'mediacodec');

  const VideoOutput(this.label, this.vo, this.hwdec);

  final String label;
  final String? vo;
  final String? hwdec;
}

/// Mesures relevées chaque seconde pendant la lecture.
class PlaybackStats {
  const PlaybackStats({
    this.reserve = 0,
    this.receivedMbps = 0,
    this.streamMbps = 0,
    this.speed = 1,
    this.size = '',
    this.codec = '',
    this.decoder = '',
    this.droppedFrames = 0,
  });

  final double reserve;
  final double receivedMbps;
  final double streamMbps;
  final double speed;
  final String size;
  final String codec;
  final String decoder;
  final int droppedFrames;
}

/// Lecture d'une chaîne en direct, de l'ouverture à la fermeture.
class LiveSession extends ChangeNotifier {
  LiveSession({
    required this.source,
    required this.maxBytes,
    this.output = VideoOutput.standard,
    this.policy = const ReservePolicy(),
  });

  final Uri source;
  final int maxBytes;
  final VideoOutput output;
  final ReservePolicy policy;

  final Player player = Player();
  late final VideoController video = VideoController(
    player,
    configuration: VideoControllerConfiguration(
      vo: output.vo,
      hwdec: output.hwdec,
    ),
  );

  LiveRelay? _relay;
  Timer? _timer;
  bool _disposed = false;
  bool _reading = false;
  int _lastReceived = 0;
  final _sinceLast = Stopwatch();

  RelayStatus relayStatus = RelayStatus.connecting;
  int? httpCode;
  PlaybackStats stats = const PlaybackStats();

  /// La lecture attend que la réserve se remplisse.
  bool waiting = true;

  /// Gels survenus une fois la lecture partie.
  int freezes = 0;
  bool _started = false;

  int get reconnections => _relay?.reconnections ?? 0;

  NativePlayer get _mpv => player.platform! as NativePlayer;

  Future<void> start() async {
    for (final MapEntry(:key, :value) in policy.mpvOptions(maxBytes).entries) {
      await _mpv.setProperty(key, value);
    }
    final relay = await LiveRelay.start(source, onStatus: _onRelayStatus);
    if (_disposed) return relay.close();
    _relay = relay;
    await player.open(Media(relay.uri.toString()));
    if (_disposed) return;
    _sinceLast.start();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
  }

  void _onRelayStatus(RelayStatus status, int? code) {
    if (_disposed) return;
    // Un nouvel essai n'efface pas la cause affichée; seul un flux reçu le fait.
    if (status != RelayStatus.connecting) {
      relayStatus = status;
      httpCode = code;
    }
    notifyListeners();
  }

  Future<void> _tick() async {
    if (_reading) return;
    _reading = true;
    try {
      Future<String> read(String name) => _mpv.getProperty(name);
      Future<double> number(String name) async =>
          double.tryParse(await read(name)) ?? 0;

      final reserve = await number('demuxer-cache-duration');
      final paused = await read('paused-for-cache') == 'yes';
      final position = await number('time-pos');
      final bitrate = await number('video-bitrate');
      final width = await read('width');
      final next = PlaybackStats(
        reserve: reserve,
        receivedMbps: _receivedMbps(),
        streamMbps: bitrate / 1e6,
        speed: policy.nextSpeed(reserve: reserve, current: stats.speed),
        size: width.isEmpty ? '' : '$width × ${await read('height')}',
        codec: await read('video-format'),
        decoder: await read('hwdec-current'),
        droppedFrames:
            (await number('frame-drop-count') +
                    await number('decoder-frame-drop-count'))
                .round(),
      );
      if (_disposed) return;
      if (next.speed != stats.speed) {
        await _mpv.setProperty('speed', '${next.speed}');
      }
      if (_disposed) return;
      if (paused && !waiting && _started) freezes++;
      waiting = paused || (!_started && position <= 0);
      if (!waiting) _started = true;
      stats = next;
      notifyListeners();
    } on Object {
      // Le lecteur se ferme pendant la lecture des mesures.
      if (!_disposed) rethrow;
    } finally {
      _reading = false;
    }
  }

  double _receivedMbps() {
    final received = _relay?.receivedBytes ?? 0;
    final seconds = _sinceLast.elapsedMicroseconds / 1e6;
    final mbps = seconds == 0
        ? 0.0
        : (received - _lastReceived) * 8 / 1e6 / seconds;
    _lastReceived = received;
    _sinceLast.reset();
    return mbps;
  }

  /// Ferme d'abord la connexion au fournisseur : l'abonnement n'en permet
  /// souvent qu'une.
  @override
  void dispose() {
    _disposed = true;
    _timer?.cancel();
    unawaited(_relay?.close());
    unawaited(player.dispose());
    super.dispose();
  }
}
