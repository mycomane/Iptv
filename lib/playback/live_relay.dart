import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'ts_splicer.dart';

enum RelayStatus {
  connecting,
  streaming,

  /// Coupure réseau ou flux interrompu; un nouvel essai suit.
  interrupted,

  /// Le serveur répond, mais refuse le flux; un nouvel essai suit.
  refused,
}

/// Petit serveur local entre le fournisseur et mpv.
///
/// mpv lit un flux continu sur l'appareil; quand le vrai flux coupe, le relais
/// le rouvre et continue d'écrire à la suite. mpv ne voit jamais de fin, donc
/// il garde sa réserve et la lecture se poursuit. Le relais ferme toujours
/// l'ancienne connexion avant d'en ouvrir une autre.
class LiveRelay {
  LiveRelay._(this._server, this._source, this._onStatus);

  static const _connectTimeout = Duration(seconds: 8);
  static const _silenceTimeout = Duration(seconds: 10);
  static const _retryDelay = Duration(seconds: 1);
  static const _refusedDelay = Duration(seconds: 3);

  final HttpServer _server;
  final Uri _source;
  final void Function(RelayStatus status, int? httpCode) _onStatus;

  // Les autres applis de l'appareil voient aussi 127.0.0.1.
  final String _token = List.generate(
    16,
    (_) => Random.secure().nextInt(256).toRadixString(16).padLeft(2, '0'),
  ).join();

  HttpClient? _client;
  Socket? _player;
  Future<void> _pumping = Future.value();
  bool _closed = false;

  /// Octets reçus du fournisseur depuis le début.
  int receivedBytes = 0;

  /// Nombre de fois où le flux a été rouvert.
  int reconnections = 0;

  Uri get uri => Uri.parse('http://127.0.0.1:${_server.port}/$_token.ts');

  static Future<LiveRelay> start(
    Uri source, {
    required void Function(RelayStatus status, int? httpCode) onStatus,
  }) async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    final relay = LiveRelay._(server, source, onStatus);
    server.listen((request) => unawaited(relay._serve(request)));
    return relay;
  }

  /// Coupe tout de suite la connexion au fournisseur.
  Future<void> close() async {
    _closed = true;
    _player?.destroy();
    _client?.close(force: true);
    await _server.close(force: true);
  }

  Future<void> _serve(HttpRequest request) async {
    if (_closed || request.uri.path != uri.path) {
      request.response.statusCode = HttpStatus.notFound;
      return request.response.close();
    }
    final player = await request.response.detachSocket(writeHeaders: false);
    _player?.destroy();
    _client?.close(force: true);
    _player = player;
    final previous = _pumping;
    _pumping = previous.then((_) => _pump(player));
  }

  Future<void> _pump(Socket player) async {
    bool active() => !_closed && identical(_player, player);
    void detach() {
      if (!identical(_player, player)) return;
      _player = null;
      _client?.close(force: true);
    }

    player.listen((_) {}, onError: (_) => detach(), onDone: detach);
    unawaited(player.done.then((_) => detach(), onError: (_) => detach()));
    player.write(
      'HTTP/1.1 200 OK\r\nContent-Type: video/mp2t\r\n'
      'Connection: close\r\n\r\n',
    );
    final splicer = TsSplicer();
    var streamed = false;
    while (active()) {
      if (streamed) reconnections++;
      _onStatus(RelayStatus.connecting, null);
      final client = _client = HttpClient()
        ..connectionTimeout = _connectTimeout;
      var status = RelayStatus.interrupted;
      var flowing = false;
      int? httpCode;
      try {
        final request = await client.getUrl(_source).timeout(_connectTimeout);
        final response = await request.close().timeout(_silenceTimeout);
        httpCode = response.statusCode;
        if (httpCode != HttpStatus.ok) {
          status = RelayStatus.refused;
        } else {
          await for (final chunk in response.timeout(_silenceTimeout)) {
            if (!active()) break;
            if (!flowing) {
              flowing = streamed = true;
              splicer.reconnected();
              _onStatus(RelayStatus.streaming, null);
            }
            receivedBytes += chunk.length;
            player.add(splicer.add(chunk));
            // Attend mpv : quand sa réserve est pleine, on cesse de recevoir.
            await player.flush();
          }
        }
      } on Object {
        // Coupure : on recommence. Le détail contient l'adresse, on l'ignore.
      } finally {
        client.close(force: true);
      }
      if (!active()) break;
      _onStatus(status, httpCode);
      await Future<void>.delayed(
        status == RelayStatus.refused ? _refusedDelay : _retryDelay,
      );
    }
    player.destroy();
  }
}
