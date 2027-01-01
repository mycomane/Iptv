import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'cast_target.dart';

/// Pilote un Chromecast, ou une télé qui en a un intégré, avec son lecteur
/// d'origine. Même langage que les applis de Google, sans leur trousse.
class GoogleCast extends CastTarget {
  GoogleCast(this.host, {this.port = 8009, required super.name, super.model});

  final String host;
  final int port;

  /// Le lecteur de base de Google : aucune inscription requise.
  static const _app = 'CC1AD845';
  static const _timeout = Duration(seconds: 10);
  static const _sender = 'trivue';
  static const _root = 'urn:x-cast:com.google.cast';

  SecureSocket? _socket;
  Timer? _beat;
  DateTime _heard = DateTime.now();
  var _buffer = Uint8List(0);
  int _request = 0;
  String? _transport;
  String? _session;
  int? _media;
  ({Uri uri, String title})? _wanted;

  /// Un film a une fin; une chaîne, non.
  bool _film = false;

  /// Vidéo remplacée par une autre : sa fin ne compte plus.
  int? _replaced;

  @override
  double length = 0;

  /// L'image a déjà joué.
  bool _played = false;

  /// Où en est la télé, en secondes. Elle ne le dit qu'à chaque changement.
  double _position = 0;
  final _since = Stopwatch();
  int _reloads = 0;
  double _resumedAt = 0;
  static const _maxReloads = 5;

  @override
  bool get changes => true;

  /// Les trois premiers modèles s'appellent tous « Chromecast » et ne lisent que
  /// le H.264 en HD. Les suivants ont un autre nom.
  @override
  bool refuses(String format) => plainSound && format.contains('hvc1');

  /// Ceux-là ne décodent pas le Dolby : ils le passent à la télé, qui le refuse
  /// souvent.
  @override
  bool get plainSound => model == 'Chromecast';

  /// Google numérote ses erreurs de réseau de 300 à 399.
  @override
  bool get late => detail?.startsWith('Chromecast 3') ?? false;

  @override
  double get position => _now;

  double get _now => _position + _since.elapsedMilliseconds / 1000;

  void _end(String why) {
    detail = 'Chromecast $why · ${_now.round()} s';
    tell(CastState.ended);
  }

  /// Un direct ne finit pas : la télé a perdu le fil, on la remet où elle était.
  /// Faux si elle n'y arrive pas.
  bool _resume(String why) {
    final transport = _transport;
    if (transport == null || !_played || _now < 1) return false;
    if (_reloads >= _maxReloads && _now - _resumedAt <= 120) return false;
    // Une longue lecture sans accroc efface les essais d'avant.
    if (_now - _resumedAt > 120) _reloads = 0;
    _reloads++;
    _resumedAt = _now;
    // Certaines télés lisent la liste une fois et la croient finie.
    if (!_film) {
      _wanted = (
        uri: _wanted!.uri.resolve(CastTarget.plainList),
        title: _wanted!.title,
      );
    }
    detail = 'Chromecast $why · ${_now.round()} s';
    _position = _now + (why == 'ERROR' ? 2 : 0);
    _since
      ..stop()
      ..reset();
    _media = null;
    tell(CastState.waiting);
    _load(transport);
    return true;
  }

  @override
  Future<void> load(Uri uri, String title, {double? from}) async {
    _wanted = (uri: uri, title: title);
    _film = from != null;
    _played = false;
    _position = from ?? 0;
    _since
      ..stop()
      ..reset();
    _resumedAt = 0;
    _reloads = 0;
    length = 0;
    // Déjà sur la télé : l'épisode suivant y prend la place.
    if (_transport case final transport?) {
      _replaced = _media;
      _media = null;
      return _load(transport);
    }
    _replaced = null;
    final SecureSocket socket;
    try {
      socket = _socket = await SecureSocket.connect(
        host,
        port,
        timeout: _timeout,
        // Chaque Chromecast a son propre certificat, signé par lui-même.
        onBadCertificate: (_) => true,
      );
    } on Exception {
      return tell(CastState.failed);
    }
    void lost() {
      if (identical(_socket, socket)) {
        _drop();
        _end('connexion perdue');
      }
    }

    _heard = DateTime.now();
    socket.listen(_onData, onError: (_) => lost(), onDone: lost);
    unawaited(socket.done.then((_) {}, onError: (_) => lost()));
    _beat = Timer.periodic(const Duration(seconds: 5), (_) {
      if (DateTime.now().difference(_heard).inSeconds > 20) return lost();
      _send('receiver-0', 'tp.heartbeat', {'type': 'PING'});
    });
    _send('receiver-0', 'tp.connection', {'type': 'CONNECT'});
    _ask('receiver-0', 'receiver', {'type': 'LAUNCH', 'appId': _app});
  }

  @override
  void play() => _control('PLAY');

  @override
  void pause() => _control('PAUSE');

  @override
  void seek(double seconds) {
    if ((_transport, _media) case (final transport?, final media?)) {
      _position = seconds;
      _since.reset();
      _ask(transport, 'media', {
        'type': 'SEEK',
        'mediaSessionId': media,
        'currentTime': seconds,
      });
    }
  }

  @override
  Future<void> stop() async {
    final socket = _socket;
    if (socket == null) return;
    // Rend la télé, plutôt que de la laisser sur une image arrêtée.
    if (_session case final session?) {
      _ask('receiver-0', 'receiver', {'type': 'STOP', 'sessionId': session});
    }
    _drop();
    try {
      await socket.flush();
      await socket.close();
    } on Exception {
      // Déjà partie.
    }
    socket.destroy();
  }

  void _drop() {
    _beat?.cancel();
    _socket = null;
    _transport = _session = null;
    _media = null;
  }

  void _control(String type) {
    if ((_transport, _media) case (final transport?, final media?)) {
      _ask(transport, 'media', {'type': type, 'mediaSessionId': media});
    }
  }

  void _onMessage(String space, Map<String, dynamic> message) {
    _heard = DateTime.now();
    switch (message['type']) {
      case 'PING':
        _send('receiver-0', 'tp.heartbeat', {'type': 'PONG'});
      case 'RECEIVER_STATUS':
        final apps =
            (message['status'] as Map?)?['applications'] as List? ?? const [];
        final app = apps
            .cast<Map<String, dynamic>>()
            .where((a) => a['appId'] == _app)
            .firstOrNull;
        if (app?['transportId'] case final String transport
            when _transport == null) {
          _transport = transport;
          _session = app!['sessionId'] as String?;
          _send(transport, 'tp.connection', {'type': 'CONNECT'});
          _load(transport);
        } else if (app == null && _transport != null) {
          // Quelqu'un a pris la télé pour autre chose.
          unawaited(stop());
          _end('autre appli');
        }
      case 'MEDIA_STATUS':
        final list = message['status'] as List? ?? const [];
        if (list.isEmpty) return;
        final status = list.first as Map<String, dynamic>;
        final id = status['mediaSessionId'] as int?;
        final idle = status['playerState'] == 'IDLE';
        // La fin d'une vidéo déjà relancée : elle ne compte plus.
        if (idle && _reloads > 0 && id != _media) return;
        if (idle && _replaced != null && id == _replaced) return;
        _media = id;
        if ((status['media'] as Map?)?['duration'] case final num all) {
          length = all.toDouble();
        }
        if (!idle) {
          if (status['currentTime'] case final num at when at > 0) {
            _position = at.toDouble();
            _since.reset();
          }
          status['playerState'] == 'PLAYING' ? _since.start() : _since.stop();
        }
        switch (status['playerState']) {
          case 'PLAYING':
            _played = true;
            tell(CastState.playing);
          case 'PAUSED':
            tell(CastState.paused);
          case 'BUFFERING' || 'LOADING':
            tell(CastState.waiting);
          case 'IDLE' when status['idleReason'] == 'ERROR':
            if (!_resume('ERROR')) tell(CastState.failed);
          case 'IDLE' when status['idleReason'] == 'FINISHED':
            // Trop tôt : la télé a perdu le fil, comme pour un direct.
            final early = length > 0 && _now < length - 30;
            if (_film && !(early && _resume('FINISHED'))) {
              tell(CastState.finished);
            } else if (!_film && !_resume('FINISHED')) {
              _end('FINISHED');
            }
          case 'IDLE' when status['idleReason'] != null:
            _end('${status['idleReason']}');
        }
      case 'ERROR':
        detail = 'Chromecast ${message['detailedErrorCode'] ?? ''}';
      case 'LAUNCH_ERROR' || 'LOAD_FAILED':
        final code = message['detailedErrorCode'] ?? message['reason'];
        if (code != null) detail = 'Chromecast $code';
        tell(CastState.failed);
      case 'CLOSE' when _transport != null:
        unawaited(stop());
        _end('CLOSE');
    }
  }

  void _load(String transport) => _ask(transport, 'media', {
    'type': 'LOAD',
    'autoplay': true,
    // La liste commence sur une image propre : partir de là, pas du direct.
    'currentTime': max(0.1, _position),
    'media': {
      'contentId': '${_wanted!.uri}',
      'contentType': 'application/x-mpegurl',
      'streamType': _film ? 'BUFFERED' : 'LIVE',
      if (!_film || _wanted!.uri.path.endsWith(CastTarget.tsList)) ...{
        'hlsSegmentFormat': 'ts',
        'hlsVideoSegmentFormat': 'mpeg2_ts',
      } else ...{
        'hlsSegmentFormat': 'fmp4',
        'hlsVideoSegmentFormat': 'fmp4',
      },
      'metadata': {'metadataType': 0, 'title': _wanted!.title},
    },
  });

  void _ask(String to, String space, Map<String, Object?> message) =>
      _send(to, space, {...message, 'requestId': ++_request});

  void _send(String to, String space, Map<String, Object?> message) {
    final socket = _socket;
    if (socket == null) return;
    final body = encode(_sender, to, '$_root.$space', jsonEncode(message));
    socket.add(body);
  }

  void _onData(Uint8List data) {
    final (messages, rest) = decode(Uint8List.fromList([..._buffer, ...data]));
    _buffer = rest;
    for (final (space, text) in messages) {
      try {
        _onMessage(space, jsonDecode(text) as Map<String, dynamic>);
      } on FormatException {
        // Message d'un autre genre : sans intérêt ici.
      }
    }
  }

  /// Une enveloppe : longueur sur 4 octets, puis le message en protobuf.
  static Uint8List encode(String from, String to, String space, String text) {
    final out = BytesBuilder();
    void varint(int value) {
      var v = value;
      while (v > 0x7F) {
        out.addByte(v & 0x7F | 0x80);
        v >>= 7;
      }
      out.addByte(v);
    }

    void string(int field, String value) {
      final bytes = utf8.encode(value);
      out.addByte(field << 3 | 2);
      varint(bytes.length);
      out.add(bytes);
    }

    out.add([1 << 3, 0]);
    string(2, from);
    string(3, to);
    string(4, space);
    out.add([5 << 3, 0]);
    string(6, text);
    final body = out.takeBytes();
    return Uint8List(4 + body.length)
      ..buffer.asByteData().setUint32(0, body.length)
      ..setAll(4, body);
  }

  /// Rend les messages entiers (espace, texte), et les octets en trop.
  static (List<(String, String)>, Uint8List) decode(Uint8List data) {
    final messages = <(String, String)>[];
    var at = 0;
    while (at + 4 <= data.length) {
      final length = ByteData.sublistView(data, at).getUint32(0);
      final end = at + 4 + length;
      if (end > data.length) break;
      final fields = <int, String>{};
      var i = at + 4;
      int varint() {
        var value = 0, shift = 0;
        while (i < end) {
          final byte = data[i++];
          value |= (byte & 0x7F) << shift;
          if (byte < 0x80) break;
          shift += 7;
        }
        return value;
      }

      while (i < end) {
        final tag = varint();
        if (tag & 7 == 0) {
          varint();
        } else if (tag & 7 == 2) {
          final size = varint();
          if (i + size > end) break;
          fields[tag >> 3] = utf8.decode(
            Uint8List.sublistView(data, i, i + size),
            allowMalformed: true,
          );
          i += size;
        } else {
          break;
        }
      }
      if ((fields[4], fields[6]) case (final space?, final text?)) {
        messages.add((space, text));
      }
      at = end;
    }
    return (messages, data.sublist(at));
  }
}
