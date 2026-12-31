import '../lang.dart';

import 'dart:async';
import 'dart:collection';

import 'package:flutter/foundation.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';

import 'live_relay.dart';
import 'relay.dart';
import 'reserve_policy.dart';

/// Façon d'envoyer l'image à l'écran.
enum VideoOutput {
  /// Rendu par le processeur graphique : le plus compatible. Sur Android, la
  /// puce peut refuser de recopier ses images; le processeur décode alors, trop
  /// lentement pour le 4K.
  standard('Standard', null, 'auto-safe'),

  /// Le décodeur matériel écrit directement à l'écran : le plus léger.
  direct('Direct', 'mediacodec_embed', 'mediacodec');

  const VideoOutput(this.label, this.vo, this.hwdec);

  final String label;
  final String? vo;
  final String hwdec;
}

/// Mesures relevées chaque seconde pendant la lecture.
class PlaybackStats {
  const PlaybackStats({
    this.position = Duration.zero,
    this.duration = Duration.zero,
    this.reserve = 0,
    this.receivedMbps = 0,
    this.streamMbps = 0,
    this.speed = 1,
    this.size = '',
    this.codec = '',
    this.fps = 0,
    this.interlaced = false,
    this.sound = '',
    this.decoder = '',
    this.display = '',
    this.skippedFrames = 0,
    this.lostFrames = 0,
  });

  final Duration position;

  /// Nulle en direct.
  final Duration duration;
  final double reserve;
  final double receivedMbps;
  final double streamMbps;
  final double speed;
  final String size;
  final String codec;
  final double fps;
  final bool interlaced;
  final String sound;

  String get format => codec.isEmpty
      ? ''
      : [
          codec,
          if (fps > 0) tr('${fps.round()} im/s', '${fps.round()} fps'),
          if (interlaced) tr('entrelacé', 'interlaced'),
          if (sound.isNotEmpty) tr('son $sound', 'audio $sound'),
        ].join(' · ');

  final String decoder;
  final String display;

  /// Images que mpv n'a pas montrées, les croyant en retard.
  final int skippedFrames;

  /// Images que la puce ou le processeur n'a pas rendues à temps.
  final int lostFrames;
}

/// Lecture d'un flux, de l'ouverture à la fermeture.
class PlaybackSession extends ChangeNotifier {
  PlaybackSession({
    required this.openRelay,
    required this.maxBytes,
    this.output = VideoOutput.standard,
    this.policy = const ReservePolicy(),
    this.showVideo = true,
  });

  final Future<Relay> Function() openRelay;
  final int maxBytes;
  final VideoOutput output;
  final ReservePolicy policy;

  /// Faux dans les tests, où il n'y a pas d'écran.
  final bool showVideo;

  final Player player = Player(
    configuration: const PlayerConfiguration(logLevel: MPVLogLevel.warn),
  );
  late final VideoController video = VideoController(
    player,
    configuration: VideoControllerConfiguration(
      vo: output.vo,
      hwdec: output.hwdec,
    ),
  );

  /// L'image a sa propre couche, sous l'interface : aucune texture à dessiner.
  bool get ownLayer => (video.id.value ?? 0) < 0;

  Relay? _relay;
  Timer? _timer;
  bool _disposed = false;
  bool _reading = false;
  int _undecodedTicks = 0;
  bool _chipless = false;
  StreamSubscription<PlayerLog>? _logs;
  final _clock = Stopwatch();
  final _received = Queue<(Duration, int)>();

  static const _surfaceTimeout = Duration(seconds: 3);
  static const _rateWindow = 10;
  static const _undecodedLimit = 3;

  /// Mesures requises avant de juger la connexion.
  static const _rateSamples = 5;
  static final _decoderLog = RegExp(
    'mediacodec|hwdec|codec',
    caseSensitive: false,
  );

  /// Dernier avertissement de mpv au sujet du décodage.
  String? decoderMessage;

  RelayStatus relayStatus = RelayStatus.connecting;
  int? httpCode;
  PlaybackStats stats = const PlaybackStats();

  /// La lecture attend que la réserve se remplisse.
  bool waiting = true;

  /// Réserve à atteindre, en secondes, pour sortir d'un gel.
  late int restartAt = policy.restart;

  /// La connexion ne suit pas la vidéo : [restartAt] a été relevé.
  bool get tooSlow => restartAt > policy.restart;

  /// Gels survenus une fois la lecture partie.
  int freezes = 0;
  bool _started = false;

  /// L’image a commencé à jouer.
  bool get started => _started;

  /// Durée lue par la puce, en affichage direct.
  int decodedSeconds = 0;

  /// La puce ne décode pas, ou plus : mpv a éteint l'image et jeté la réserve
  /// d'images, il faut rouvrir la chaîne.
  bool get undecodable => _undecodedTicks >= _undecodedLimit;

  int get reconnections => _relay?.reconnections ?? 0;

  NativePlayer get _mpv => player.platform! as NativePlayer;

  Future<void> start({Duration? startAt}) async {
    // Avant tout : `Player.open` n'attend la sortie vidéo que si elle existe
    // déjà. Ouvert trop tôt, mpv ne trouve pas la puce de décodage et reste sur
    // le processeur.
    if (showVideo) {
      await _prepareVideo();
    } else {
      // Ni carte son ni écran, mais on décode quand même l'image.
      await _mpv.setProperty('ao', 'null');
      await _mpv.setProperty('vid', 'auto');
    }
    if (_disposed) return;
    _logs = player.stream.log.listen(_onLog);
    for (final MapEntry(:key, :value) in policy.mpvOptions(maxBytes).entries) {
      await _mpv.setProperty(key, value);
    }
    // La puce remet l'image sans délai : même un peu tard, elle vaut mieux
    // qu'un trou. C'est l'écran qui choisit la plus récente.
    if (output == VideoOutput.direct) {
      await _mpv.setProperty('framedrop', 'no');
    }
    // Sinon, mpv montre d'office les sous-titres marqués « par défaut ».
    await _mpv.setProperty('sid', 'no');
    final relay = await openRelay();
    if (_disposed) return relay.close();
    _relay = relay..onStatus = _onRelayStatus;
    if (relay.receivedBytes > 0) relayStatus = RelayStatus.streaming;
    await player.open(Media('${relay.uri}', start: startAt));
    if (_disposed) return;
    _clock.start();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
  }

  Future<void> _prepareVideo() async {
    final controller = video;
    final platform = await controller.platform.future;
    // Dans un téléphone simulé, le processeur décode d'office.
    _chipless = platform.configuration.hwdec == 'no';
    if (controller.id.value != null) return;
    final ready = Completer<void>();
    void listener() {
      if (controller.id.value != null && !ready.isCompleted) ready.complete();
    }

    controller.id.addListener(listener);
    await ready.future.timeout(_surfaceTimeout, onTimeout: () {});
    controller.id.removeListener(listener);
  }

  void _onLog(PlayerLog log) {
    final text = '${log.prefix}: ${log.text.trim()}';
    // Banal dans les MKV, et sans effet.
    if (text.contains('missing PTS')) return;
    if (text.contains(_decoderLog)) decoderMessage = text;
  }

  /// En affichage direct, l'écran est noir dès que la puce ne décode plus.
  void _checkDecoder(String decoder) {
    if (_chipless || output != VideoOutput.direct) return;
    if (!_started || waiting) return;
    if (decoder == output.hwdec) {
      decodedSeconds++;
      _undecodedTicks = 0;
    } else {
      _undecodedTicks++;
    }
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
      final seeking = await read('seeking') == 'yes';
      final position = await number('time-pos');
      final bitrate = await number('video-bitrate');
      final width = await read('width');
      final next = PlaybackStats(
        position: _seconds(position),
        duration: _seconds(await number('duration')),
        reserve: reserve,
        receivedMbps: _receivedMbps(),
        streamMbps: bitrate / 1e6,
        speed: policy.nextSpeed(reserve: reserve, current: stats.speed),
        size: width.isEmpty ? '' : '$width × ${await read('height')}',
        codec: await read('video-format'),
        fps: await number('container-fps'),
        interlaced: await read('video-frame-info/interlaced') == 'yes',
        sound: await read('current-tracks/audio/codec'),
        decoder: await read('hwdec-current'),
        display: await read('current-vo'),
        skippedFrames: (await number('frame-drop-count')).round(),
        lostFrames: (await number('decoder-frame-drop-count')).round(),
      );
      if (_disposed) return;
      if (next.speed != stats.speed) {
        await _mpv.setProperty('speed', '${next.speed}');
      }
      if (_disposed) return;
      if (paused && !waiting && _started) freezes++;
      waiting = paused || seeking || (!_started && position <= 0);
      if (!waiting && !_started) {
        _started = true;
        await _mpv.setProperty('cache-pause-wait', '${policy.restart}');
        if (_disposed) return;
      }
      stats = next;
      if (_relay case final LiveRelay relay when !_replaying) {
        relay.played(position);
      }
      // Pendant un saut, le débit mesuré ne veut encore rien dire.
      final judged = _started && _received.length > _rateSamples;
      final restart = judged
          ? policy.restartFor(
              receivedMbps: next.receivedMbps,
              streamMbps: next.streamMbps,
              maxBytes: maxBytes,
            )
          : policy.restart;
      if (_started && restart != restartAt) {
        restartAt = restart;
        await _mpv.setProperty('cache-pause-wait', '$restart');
        if (_disposed) return;
      }
      _checkDecoder(next.decoder);
      notifyListeners();
    } on Object {
      // Le lecteur se ferme pendant la lecture des mesures.
      if (!_disposed) rethrow;
    } finally {
      _reading = false;
    }
  }

  bool _replaying = false;

  /// mpv vient de changer sa façon de dessiner, à [position], et a jeté ses
  /// images d'avance. En direct, elles seraient perdues : on les lui redonne.
  Future<void> redrawn(double position, {bool paused = false}) async {
    waiting = true;
    _received.clear();
    final relay = _relay;
    if (_disposed || relay is! LiveRelay || !relay.replay(position)) return;
    _replaying = true;
    try {
      // Tout est déjà sur l'appareil : inutile d'attendre.
      await _mpv.setProperty('cache-pause-initial', 'no');
      if (_disposed) return;
      await player.open(Media('${relay.uri}'), play: !paused);
    } finally {
      _replaying = false;
    }
  }

  static Duration _seconds(double value) =>
      Duration(milliseconds: (value * 1000).round());

  Future<void> seek(Duration position) {
    // L'attente qui suit est voulue : ce n'est pas un gel.
    waiting = true;
    _received.clear();
    return player.seek(position);
  }

  /// Moyenne sur dix secondes : les serveurs envoient par à-coups.
  double _receivedMbps() {
    final now = (_clock.elapsed, _relay?.receivedBytes ?? 0);
    _received.add(now);
    if (_received.length > _rateWindow + 1) _received.removeFirst();
    final first = _received.first;
    final micros = (now.$1 - first.$1).inMicroseconds;
    return micros == 0 ? 0 : (now.$2 - first.$2) * 8 / micros;
  }

  /// Libère la connexion au fournisseur; la réserve continue de jouer.
  void stopReceiving() => _relay?.stopReceiving();

  /// Ferme d'abord la connexion au fournisseur : l'abonnement n'en permet
  /// souvent qu'une.
  @override
  void dispose() {
    _disposed = true;
    _timer?.cancel();
    unawaited(_logs?.cancel());
    unawaited(_relay?.close());
    unawaited(player.dispose());
    super.dispose();
  }
}
