import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'relay.dart';

/// Relaie un fichier (film, épisode). mpv peut y sauter où il veut; après une
/// coupure, on redemande la suite à l'octet près.
class FileRelay implements Relay {
  FileRelay._(this._server, this._source);

  static const _connectTimeout = Duration(seconds: 8);
  static const _silenceTimeout = Duration(seconds: 10);
  static const _retryDelay = Duration(seconds: 1);

  /// Après un saut, le fournisseur refuse tant qu'il croit l'ancienne connexion
  /// ouverte : on insiste d'abord vite, sans alarmer personne.
  static const _refusedDelays = [200, 300, 500, 1000, 2000, 3000];
  static const _quietRefusals = 4;

  final HttpServer _server;
  final Uri _source;

  @override
  void Function(RelayStatus status, int? httpCode) onStatus = (_, _) {};

  // Les autres applis de l'appareil voient aussi 127.0.0.1.
  final String _token = List.generate(
    16,
    (_) => Random.secure().nextInt(256).toRadixString(16).padLeft(2, '0'),
  ).join();

  HttpClient? _client;
  Socket? _player;
  Future<void> _pumping = Future.value();
  int _generation = 0;
  bool _closed = false;

  @override
  int receivedBytes = 0;

  @override
  int reconnections = 0;

  @override
  Uri get uri => Uri.parse('http://127.0.0.1:${_server.port}/$_token');

  static Future<FileRelay> start(Uri source) async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    final relay = FileRelay._(server, source);
    server.listen((request) => unawaited(relay._serve(request)));
    return relay;
  }

  @override
  void stopReceiving() {
    _generation++;
    _client?.close(force: true);
  }

  @override
  Future<void> close() async {
    _closed = true;
    stopReceiving();
    _player?.destroy();
    await _server.close(force: true);
  }

  Future<void> _serve(HttpRequest request) async {
    if (_closed || request.uri.path != uri.path) {
      request.response.statusCode = HttpStatus.notFound;
      return request.response.close();
    }
    final range = RegExp(r'^bytes=(\d+)-(\d+)?$')
        .firstMatch(request.headers.value(HttpHeaders.rangeHeader) ?? '');
    final from = int.parse(range?[1] ?? '0');
    final last = int.tryParse(range?[2] ?? '');
    final player = await request.response.detachSocket(writeHeaders: false);
    if (_closed) return player.destroy();
    // mpv demande un autre endroit avant de lâcher l'ancien.
    _player?.destroy();
    _player = player;
    void detach() {
      if (!identical(_player, player)) return;
      _player = null;
      stopReceiving();
    }

    player.listen((_) {}, onError: (_) => detach(), onDone: detach);
    unawaited(player.done.then((_) => detach(), onError: (_) => detach()));
    stopReceiving();
    final generation = _generation;
    _pumping = _pumping.then((_) => _pump(generation, player, from, last));
  }

  Future<void> _pump(int generation, Socket player, int from, int? last) async {
    bool active() => !_closed && generation == _generation;
    var next = from;

    /// Premier octet après la fin, une fois les en-têtes envoyés à mpv.
    int? end;
    var answered = false;
    var refusals = 0;
    while (active()) {
      onStatus(RelayStatus.connecting, null);
      final client = _client = HttpClient()
        ..connectionTimeout = _connectTimeout;
      var status = RelayStatus.interrupted;
      int? httpCode;
      try {
        final request = await client.getUrl(_source).timeout(_connectTimeout);
        request.headers.set(HttpHeaders.rangeHeader, 'bytes=$next-');
        final response = await request.close().timeout(_silenceTimeout);
        httpCode = response.statusCode;
        final partial = httpCode == HttpStatus.partialContent;
        if (httpCode == HttpStatus.requestedRangeNotSatisfiable) {
          if (!answered) {
            player.write(
              'HTTP/1.1 416 Range Not Satisfiable\r\n'
              'Content-Length: 0\r\nConnection: close\r\n\r\n',
            );
          }
          return await _finish(player);
        }
        if (!partial && httpCode != HttpStatus.ok) {
          status = RelayStatus.refused;
        } else {
          refusals = 0;
          final total = partial
              ? _total(response.headers.value(HttpHeaders.contentRangeHeader))
              : response.contentLength < 0
              ? null
              : response.contentLength;
          // Un serveur qui ignore la demande renvoie tout depuis le début.
          var skip = partial ? 0 : next;
          if (!active()) break;
          if (!answered) {
            answered = true;
            if (total != null) {
              end = last == null ? total : min(last + 1, total);
            }
            _answer(player, next, end, total, response.headers.contentType);
          } else {
            reconnections++;
          }
          onStatus(RelayStatus.streaming, null);
          await for (var chunk in response.timeout(_silenceTimeout)) {
            if (!active()) break;
            receivedBytes += chunk.length;
            if (skip > 0) {
              final dropped = min(skip, chunk.length);
              skip -= dropped;
              chunk = chunk.sublist(dropped);
            }
            final limit = end;
            if (limit != null && next + chunk.length > limit) {
              chunk = chunk.sublist(0, limit - next);
            }
            if (chunk.isNotEmpty) {
              player.add(chunk);
              next += chunk.length;
              // Quand la réserve de mpv est pleine, on cesse de recevoir.
              await player.flush();
            }
            if (next == limit) break;
          }
          // Sans taille annoncée, la fin du flux est la fin du fichier.
          if (active() && (end == null || next >= end)) {
            return await _finish(player);
          }
        }
      } on Object {
        // Coupure : on recommence. Le détail contient l'adresse, on l'ignore.
      } finally {
        client.close(force: true);
      }
      if (!active()) break;
      if (status == RelayStatus.refused) {
        final delay = _refusedDelays[min(refusals, _refusedDelays.length - 1)];
        if (++refusals > _quietRefusals) onStatus(status, httpCode);
        await Future<void>.delayed(Duration(milliseconds: delay));
      } else {
        onStatus(status, httpCode);
        await Future<void>.delayed(_retryDelay);
      }
    }
  }

  static void _answer(
    Socket player,
    int from,
    int? end,
    int? total,
    ContentType? type,
  ) => player.write(
    [
      if (end == null)
        'HTTP/1.1 200 OK'
      else ...[
        'HTTP/1.1 206 Partial Content',
        'Accept-Ranges: bytes',
        'Content-Range: bytes $from-${end - 1}/$total',
        'Content-Length: ${end - from}',
      ],
      'Content-Type: ${type?.mimeType ?? 'application/octet-stream'}',
      'Connection: close',
      '\r\n',
    ].join('\r\n'),
  );

  /// Tout est envoyé : on laisse mpv lire la fin.
  Future<void> _finish(Socket player) async {
    if (identical(_player, player)) _player = null;
    await player.flush();
    await player.close();
  }

  static int? _total(String? contentRange) =>
      int.tryParse(contentRange?.split('/').last ?? '');
}
