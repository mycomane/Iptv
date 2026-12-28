import 'dart:async';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import '../cast/ts_segmenter.dart';
import 'relay.dart';
import 'ts_splicer.dart';

/// Relaie une chaîne en direct.
///
/// mpv lit un flux continu sur l'appareil; quand le vrai flux coupe, le relais
/// le rouvre et continue d'écrire à la suite. mpv ne voit jamais de fin, donc
/// il garde sa réserve et la lecture se poursuit. Le relais ferme toujours
/// l'ancienne connexion avant d'en ouvrir une autre.
class LiveRelay implements Relay {
  LiveRelay._(this._server, this._source, this.onStatus, bool replays)
    : _history = replays ? TsSegmenter(minSeconds: 0) : null;

  static const _connectTimeout = Duration(seconds: 8);
  static const _silenceTimeout = Duration(seconds: 10);
  static const _retryDelay = Duration(seconds: 1);
  static const _refusedDelay = Duration(seconds: 3);

  final HttpServer _server;
  final Uri _source;

  @override
  void Function(RelayStatus status, int? httpCode) onStatus;

  // Les autres applis de l'appareil voient aussi 127.0.0.1.
  final String _token = List.generate(
    16,
    (_) => Random.secure().nextInt(256).toRadixString(16).padLeft(2, '0'),
  ).join();

  HttpClient? _client;
  Socket? _player;
  Future<void> _pumping = Future.value();

  /// Change chaque fois que le flux en cours n'a plus lieu d'être.
  int _generation = 0;
  bool _closed = false;

  /// Reçu d'avance, tant que mpv n'est pas là. Nul en temps normal.
  List<Uint8List>? _ahead;
  int _aheadBytes = 0;
  int _maxAhead = 0;
  final _playerArrived = Completer<void>();
  TsSplicer _splicer = TsSplicer();

  /// Ce que mpv a reçu sans l'avoir encore joué. Changer sa façon de dessiner
  /// lui fait jeter sa réserve d'images : on la lui redonne d'ici.
  final TsSegmenter? _history;
  final _kept = <TsSegment>[];

  /// Durée jouée avant le premier morceau gardé.
  double _keptFrom = 0;

  /// Où mpv a commencé, sur la même échelle.
  double _base = 0;
  double _lastPlayed = 0;
  bool _replaying = false;

  @override
  int receivedBytes = 0;

  @override
  int reconnections = 0;

  @override
  Uri get uri => Uri.parse('http://127.0.0.1:${_server.port}/$_token.ts');

  /// Durée reçue depuis le début, en secondes.
  double get receivedSeconds => _splicer.seconds;

  /// L'avance permise est atteinte : on ne reçoit plus.
  bool get aheadIsFull => _ahead != null && _aheadBytes >= _maxAhead;

  static void _ignore(RelayStatus status, int? httpCode) {}

  static Future<LiveRelay> start(
    Uri source, {
    void Function(RelayStatus status, int? httpCode) onStatus = _ignore,
    bool replays = false,
  }) async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    final relay = LiveRelay._(server, source, onStatus, replays);
    server.listen((request) => unawaited(relay._serve(request)));
    return relay;
  }

  /// Commence à recevoir sans attendre mpv, jusqu'à [maxBytes].
  void receiveAhead(int maxBytes) {
    _ahead = [];
    _maxAhead = maxBytes;
    _startPump();
  }

  /// À dire chaque seconde : ce qui est joué n'est plus gardé.
  void played(double position) {
    if (_replaying) return;
    // La position d'avant : la toute dernière peut déjà avoir sauté.
    _trim(_base + _lastPlayed);
    _lastPlayed = position;
  }

  void _trim(double time) {
    while (_kept.isNotEmpty && _keptFrom + _kept.first.seconds <= time) {
      _keptFrom += _kept.removeAt(0).seconds;
    }
  }

  /// mpv va rouvrir le flux : il le reprendra à [position], à l'image complète
  /// qui précède. Faux s'il n'y a rien à redonner.
  bool replay(double position) {
    if (_closed || _kept.isEmpty) return false;
    _trim(_base + position);
    _replaying = true;
    return true;
  }

  @override
  void stopReceiving() {
    _generation++;
    _client?.close(force: true);
  }

  @override
  Future<void> close() async {
    _closed = true;
    _ahead = null;
    stopReceiving();
    if (!_playerArrived.isCompleted) _playerArrived.complete();
    _player?.destroy();
    await _server.close(force: true);
  }

  Future<void> _serve(HttpRequest request) async {
    if (_closed || request.uri.path != uri.path) {
      request.response.statusCode = HttpStatus.notFound;
      return request.response.close();
    }
    final player = await request.response.detachSocket(writeHeaders: false);
    if (_closed) return player.destroy();
    _player?.destroy();
    _player = player;
    void detach() {
      if (!identical(_player, player)) return;
      _player = null;
      if (!_replaying) stopReceiving();
    }

    player.listen((_) {}, onError: (_) => detach(), onDone: detach);
    unawaited(player.done.then((_) => detach(), onError: (_) => detach()));
    player.write(
      'HTTP/1.1 200 OK\r\nContent-Type: video/mp2t\r\n'
      'Connection: close\r\n\r\n',
    );
    if (_replaying) {
      _replaying = false;
      _base = _keptFrom;
      _lastPlayed = 0;
      for (final segment in _kept) {
        player.add(segment.bytes);
      }
      player.add(_history!.pending);
      return;
    }
    final ahead = _ahead;
    if (ahead == null) return _startPump();
    // La réception est déjà en cours : elle continue vers mpv.
    ahead.forEach(player.add);
    _ahead = null;
    _playerArrived.complete();
  }

  void _startPump() {
    stopReceiving();
    final generation = _generation;
    _pumping = _pumping.then((_) => _pump(generation));
  }

  /// Attend mpv : quand sa réserve est pleine, on cesse de recevoir.
  Future<void> _deliver(Uint8List data) async {
    if (_history case final history?) {
      final first = _kept.isEmpty && _keptFrom == 0;
      _kept.addAll(history.add(data));
      if (first && _kept.isNotEmpty) _keptFrom = history.lead;
    }
    if (_ahead case final ahead?) {
      ahead.add(data);
      _aheadBytes += data.length;
      if (_aheadBytes >= _maxAhead) await _playerArrived.future;
      return;
    }
    final player = _player;
    try {
      player?.add(data);
      await player?.flush();
    } on Object {
      // mpv rouvre le flux : la suite ira au suivant.
      if (!_replaying && identical(player, _player)) rethrow;
    }
  }

  Future<void> _pump(int generation) async {
    bool active() => !_closed && generation == _generation;
    if (!active()) return;
    final splicer = _splicer = TsSplicer();
    var streamed = false;
    while (active()) {
      if (streamed) reconnections++;
      onStatus(RelayStatus.connecting, null);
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
              onStatus(RelayStatus.streaming, null);
            }
            receivedBytes += chunk.length;
            await _deliver(splicer.add(chunk));
          }
        }
      } on Object {
        // Coupure : on recommence. Le détail contient l'adresse, on l'ignore.
      } finally {
        client.close(force: true);
      }
      if (!active()) break;
      onStatus(status, httpCode);
      await Future<void>.delayed(
        status == RelayStatus.refused ? _refusedDelay : _retryDelay,
      );
    }
  }
}
