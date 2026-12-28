import 'dart:async';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'ts_segmenter.dart';

/// Offre une chaîne en HLS sur le Wi-Fi de la maison, pour une télé.
///
/// Il lit [source], le relais local : le fournisseur ne voit que lui, avec une
/// seule connexion, et la télé ne reçoit jamais l'adresse de l'abonnement.
class CastServer {
  CastServer._(this._server, this._host, this._source);

  /// Morceaux annoncés, puis gardés un peu plus longtemps : la télé peut encore
  /// en demander un qui vient de sortir de la liste.
  static const _listed = 8;
  static const _kept = 12;

  /// Durée à avoir d'avance avant d'inviter la télé.
  static const _enough = 12.0;

  final HttpServer _server;
  final String _host;
  final Uri _source;
  final _client = HttpClient();
  final _segmenter = TsSegmenter();
  final _segments = <TsSegment>[];
  final _ready = Completer<TsVideo>();
  final String _token = List.generate(
    16,
    (_) => Random.secure().nextInt(256).toRadixString(16).padLeft(2, '0'),
  ).join();
  int _first = 0;
  bool _closed = false;

  Uri get uri => Uri.parse('http://$_host:${_server.port}/$_token/live.m3u8');

  /// Se termine quand la télé peut commencer, ou dès que le format de l'image
  /// est connu s'il ne peut pas passer.
  Future<TsVideo> get ready => _ready.future;

  /// Dernière demande de la télé.
  DateTime? lastRequest;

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
    _client.close(force: true);
    _segments.clear();
    await _server.close(force: true);
  }

  Future<void> _receive() async {
    try {
      final response = await (await _client.getUrl(_source)).close();
      await for (final chunk in response) {
        if (_closed) return;
        _segmenter.add(chunk).forEach(_keep);
        final video = _segmenter.video;
        if (_ready.isCompleted || video == null) continue;
        final seconds = _segments.fold(0.0, (sum, s) => sum + s.seconds);
        if (video != TsVideo.h264 ||
            _segments.length >= 3 && seconds >= _enough) {
          _ready.complete(video);
        }
      }
    } on Object {
      // Le relais s'est fermé : c'est lui qui gère les coupures.
    }
  }

  void _keep(TsSegment segment) {
    _segments.add(segment);
    if (_segments.length > _kept) {
      _segments.removeAt(0);
      _first++;
    }
  }

  String _playlist() {
    final skipped = max(0, _segments.length - _listed);
    return [
      '#EXTM3U',
      '#EXT-X-VERSION:3',
      '#EXT-X-TARGETDURATION:${TsSegmenter.maxSeconds + 1}',
      '#EXT-X-MEDIA-SEQUENCE:${_first + skipped}',
      for (final (i, s) in _segments.indexed.skip(skipped)) ...[
        '#EXTINF:${s.seconds.toStringAsFixed(3)},',
        '${_first + i}.ts',
      ],
      '',
    ].join('\n');
  }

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
    lastRequest = DateTime.now();
    if (path.last == 'live.m3u8') {
      await _send(
        request,
        'application/vnd.apple.mpegurl',
        Uint8List.fromList(_playlist().codeUnits),
      );
      return;
    }
    final number = int.tryParse(path.last.split('.').first) ?? -1;
    final index = number - _first;
    if (index < 0 || index >= _segments.length) {
      response.statusCode = HttpStatus.notFound;
      return response.close();
    }
    await _send(request, 'video/mp2t', _segments[index].bytes);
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
