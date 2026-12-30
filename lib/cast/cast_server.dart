import 'dart:async';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'cast_target.dart';
import 'ts_segmenter.dart';

/// Offre une chaîne en HLS sur le Wi-Fi de la maison, pour une télé.
///
/// Il lit [source], le relais local : le fournisseur ne voit que lui, avec une
/// seule connexion, et la télé ne reçoit jamais l'adresse de l'abonnement.
class CastServer {
  CastServer._(this._server, this._host, this._source);

  /// Morceaux annoncés qu'on garde, pour une télé qui a pris du retard.
  static const _kept = 24;
  static const _maxKeptBytes = 80 * 1024 * 1024;

  /// Durée annoncée d'un coup au départ : c'est la réserve de la télé, qui
  /// commence au début de la liste.
  static const _lead = 24.0;

  /// Durée à avoir reçue avant d'inviter la télé. Ce qui dépasse [_lead] reste
  /// ici et couvre les coupures du fournisseur.
  static const enough = 32.0;

  /// Connexion lente : on n'attend pas plus longtemps, si [_lead] est là.
  static const _longWait = Duration(seconds: 45);

  /// Plus rien n'est reçu tant que la télé n'a pas avancé.
  static const _maxBytes = 120 * 1024 * 1024;

  final HttpServer _server;
  final String _host;
  final Uri _source;
  final _client = HttpClient();
  final _segmenter = TsSegmenter(patience: 10, wholeSounds: true);
  final _segments = <TsSegment>[];
  final _ready = Completer<TsVideo>();
  final String _token = List.generate(
    16,
    (_) => Random.secure().nextInt(256).toRadixString(16).padLeft(2, '0'),
  ).join();
  int _first = 0;

  /// Durée de chaque morceau annoncé, depuis le début.
  final _durations = <double>[];
  bool _closed = false;

  /// Morceaux de [_segments] déjà annoncés à la télé.
  int _shown = 0;

  /// Le temps qui passe à la télé, et l'heure d'annoncer la suite, en secondes.
  final _clock = Stopwatch();
  final _age = Stopwatch()..start();
  double _due = 0;
  Timer? _timer;
  int? _target;

  double get _now => _clock.elapsedMicroseconds / 1e6;

  /// Durée reçue que la télé ne connaît pas encore.
  double get reserve =>
      _segments.skip(_shown).fold(0, (sum, s) => sum + s.seconds);

  /// La télé est en pause : la suite l'attend ici.
  set held(bool held) {
    if (_timer != null) held ? _clock.stop() : _clock.start();
  }

  Uri get uri => Uri.parse('http://$_host:${_server.port}/$_token/live.m3u8');

  /// Se termine quand la télé peut commencer, ou dès que le format de l'image
  /// est connu s'il ne peut pas passer.
  Future<TsVideo> get ready => _ready.future;

  /// Débit du dernier morceau pris par la télé, et le morceau lui-même.
  double _tvMbps = 0;
  int _taken = -1;

  /// Fois où la télé a lu la liste : une seule, elle la croit finie.
  int _lists = 0;

  /// Morceaux pris et annoncés, débits de la télé et de la vidéo en Mb/s, et si
  /// le départ dépend d'images qu'on n'a pas.
  ({
    int taken,
    int listed,
    int lists,
    double tv,
    double video,
    int gaps,
    bool open,
  })?
  get progress {
    if (_shown == 0) return null;
    final last = _segments[_shown - 1];
    return (
      taken: _taken + 1,
      listed: _durations.length,
      lists: _lists,
      tv: _tvMbps,
      video: last.bytes.length * 8 / 1e6 / last.seconds,
      gaps: _segmenter.gaps,
      open: _segmenter.fresh == false,
    );
  }

  /// [host] est l'adresse de l'appareil sur le Wi-Fi.
  static Future<CastServer> start(Uri source, String host) async {
    final server = await HttpServer.bind(InternetAddress.anyIPv4, 0);
    final cast = CastServer._(server, host, source);
    server.listen((r) => unawaited(cast._serve(r).catchError((Object _) {})));
    unawaited(cast._receive());
    return cast;
  }

  Future<void> close() async {
    _closed = true;
    _timer?.cancel();
    _client.close(force: true);
    _segments.clear();
    await _server.close(force: true);
  }

  Future<void> _receive() async {
    try {
      final response = await (await _client.getUrl(_source)).close();
      await for (final chunk in response) {
        if (_closed) return;
        _segments.addAll(_segmenter.add(chunk));
        final video = _segmenter.video;
        if (!_ready.isCompleted && video != null) {
          if (video != TsVideo.h264) {
            _ready.complete(video);
          } else if (_segments.length >= 4 &&
              reserve >= (_age.elapsed > _longWait ? _lead : enough)) {
            _open();
            _ready.complete(video);
          }
        }
        while (!_closed && _waitingBytes > _maxBytes) {
          await Future<void>.delayed(const Duration(milliseconds: 500));
        }
      }
    } on Object {
      // Le relais s'est fermé : c'est lui qui gère les coupures.
    }
  }

  int get _heldBytes => _segments.fold(0, (sum, s) => sum + s.bytes.length);

  int get _waitingBytes =>
      _segments.skip(_shown).fold(0, (sum, s) => sum + s.bytes.length);

  /// Annonce les premiers morceaux, puis la suite au rythme de la lecture. Tout
  /// annoncer dès l'arrivée ferait sauter la télé près du direct, sans réserve.
  void _open() {
    // Une télé relit la liste à ce rythme : trop long, elle se viderait.
    final longest = _segments.map((s) => s.seconds).reduce(max);
    _target = _segmenter.maxSeconds = max(4, (longest + 0.5).ceil());
    var lead = 0.0;
    while (_shown < _segments.length && (_shown < 3 || lead < _lead)) {
      lead += _announce();
    }
    _due = _segments[_shown - 1].seconds;
    _clock.start();
    _timer = Timer.periodic(const Duration(milliseconds: 200), (_) => _show());
  }

  double _announce() {
    final seconds = _segments[_shown++].seconds;
    _durations.add(seconds);
    return seconds;
  }

  void _show() {
    if (_now < _due) return;
    // Vide depuis si longtemps que la télé l'est aussi : elle repart avec une
    // vraie avance, plutôt que de s'arrêter à chaque morceau.
    if (_now - _due > _lead) {
      if (reserve < _lead) return;
      _due = _now - _lead;
    }
    while (_shown < _segments.length && _now >= _due) {
      _due += _announce();
    }
    while (_shown > _kept ||
        _shown > 8 && _heldBytes - _waitingBytes > _maxKeptBytes) {
      _segments.removeAt(0);
      _first++;
      _shown--;
    }
  }

  /// La liste ne raccourcit jamais, même si les vieux morceaux n'existent plus.
  /// Le lecteur de Google fixe sa fenêtre sur la première liste : avec une liste
  /// qui glisse, il ne lui reste que quelques secondes, et au moindre retard il
  /// saute en avant, là où il n'a rien d'avance, et fige sans fin.
  ///
  /// Il commence au tout début : partir au milieu d'un morceau lui donnerait des
  /// images qui dépendent d'autres qu'il n'a pas, et son décodeur s'arrête.
  String _playlist({required bool growing}) => [
    '#EXTM3U',
    '#EXT-X-VERSION:6',
    '#EXT-X-TARGETDURATION:$_target',
    if (growing) '#EXT-X-PLAYLIST-TYPE:EVENT',
    '#EXT-X-START:TIME-OFFSET=0.1',
    '#EXT-X-MEDIA-SEQUENCE:0',
    for (final (i, seconds) in _durations.indexed) ...[
      '#EXTINF:${seconds.toStringAsFixed(3)},',
      '$i.ts',
    ],
    '',
  ].join('\n');

  Future<void> _serve(HttpRequest request) async {
    final response = request.response;
    // Le Chromecast lit la vidéo depuis une page web : sans ces en-têtes, il
    // refuse.
    response.headers
      ..set('Access-Control-Allow-Origin', '*')
      ..set('Access-Control-Allow-Headers', '*')
      ..set('Cache-Control', 'no-cache');
    if (request.method == 'OPTIONS') return response.close();
    final path = request.uri.pathSegments;
    if (_closed || path.length != 2 || path.first != _token) {
      response.statusCode = HttpStatus.notFound;
      return response.close();
    }
    final growing = path.last == 'live.m3u8';
    if (growing || path.last == CastTarget.plainList) {
      _lists++;
      await _send(
        request,
        'application/vnd.apple.mpegurl',
        Uint8List.fromList(_playlist(growing: growing).codeUnits),
      );
      return;
    }
    final number = int.tryParse(path.last.split('.').first) ?? -1;
    final index = number - _first;
    if (index < 0 || index >= _shown) {
      response.statusCode = HttpStatus.notFound;
      return response.close();
    }
    final bytes = _segments[index].bytes;
    final clock = Stopwatch()..start();
    await _send(request, 'video/mp2t', bytes);
    _taken = number;
    _tvMbps = bytes.length * 8 / max(1, clock.elapsedMicroseconds);
  }

  Future<void> _send(HttpRequest request, String type, Uint8List bytes) {
    final response = request.response;
    response.headers
      ..set('Content-Type', type)
      ..contentLength = bytes.length;
    if (request.method != 'HEAD') response.add(bytes);
    return response.close();
  }
}
