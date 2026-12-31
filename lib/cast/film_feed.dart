import 'dart:async';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'cast_target.dart';
import 'fmp4.dart';
import 'mkv.dart';
import 'mp4.dart';
import 'sound_mixer.dart';
import 'ts_muxer.dart';

/// Offre un film en HLS sur le Wi-Fi de la maison, pour une télé.
///
/// Le film est remballé en morceaux au fur et à mesure, sans recompresser.
/// Il lit [source], le relais local : le fournisseur ne voit que lui, avec
/// une seule connexion, et la télé ne reçoit jamais l'adresse de l'abonnement.
class FilmFeed {
  FilmFeed._(this._server, this._host, this._file, this._mixer);

  /// Un morceau commence sur une image complète et dure au moins ceci.
  static const _seconds = 6.0;

  /// Préparé d'avance : couvre les coupures du fournisseur.
  static const _maxAhead = 96 * 1024 * 1024;

  final HttpServer _server;
  final String _host;
  final RemoteFile _file;
  final SoundMixer? _mixer;
  final String _token = List.generate(
    16,
    (_) => Random.secure().nextInt(256).toRadixString(16).padLeft(2, '0'),
  ).join();

  late final FilmFile _film;
  final _tracks = <Mp4Track>[];
  late final Uint8List _header;

  /// Premier son de la piste, en secondes.
  double _soundStart = 0;

  /// Le son converti en stéréo, s'il le faut.
  ({Uint8List setup, int rate, int channels, MkvTrack stereo})? _folded;

  /// Où en est la conversion, en sons depuis le début de la piste.
  int _mixFrom = 0;
  int _mixIn = -1;
  int _mixOut = 0;

  /// Où commence chaque morceau.
  final _starts = <MkvCue>[];

  /// Morceaux prêts, et ceux qu'une télé attend.
  final _ready = <int, Uint8List>{};
  final _waiting = <int, List<Completer<Uint8List?>>>{};

  /// Prochain morceau que la télé voudra.
  int _wanted = 0;
  int taken = 0;
  bool _closed = false;
  Completer<void>? _wake;

  /// Connexions ouvertes chez le relais.
  int get opened => _file.opened;

  double get duration => _film.duration;
  int get count => _starts.length;

  /// Durée prête d'avance ici.
  double get reserve {
    var seconds = 0.0;
    for (var i = _wanted; _ready.containsKey(i); i++) {
      seconds += _length(i);
    }
    return seconds;
  }

  double _length(int i) =>
      (i + 1 < _starts.length
          ? _starts[i + 1].time
          : max(duration, _starts[i].time + 1)) -
      _starts[i].time;

  Uri get uri => Uri.parse(
    'http://$_host:${_server.port}/$_token/'
    '${_ts == null ? 'film.m3u8' : CastTarget.tsList}',
  );

  /// L'emballage des chaînes en direct, pour les télés qui refusent l'autre.
  TsMuxer? _ts;

  /// Vrai si le film peut encore être emballé autrement.
  bool get canChange => _ts == null && TsMuxer.takes(_tracks.first);

  /// Change d'emballage : [uri] n'est plus la même.
  void change() {
    _ts = TsMuxer(_tracks.first, _tracks.elementAtOrNull(1));
    _ready.clear();
    _continue();
  }

  /// [audio] est le rang de la piste de son voulue. Lance [MkvException] si le
  /// film ne peut pas passer.
  static Future<FilmFeed> start(
    Uri source,
    String host, {
    int audio = 0,
    SoundMixer? mixer,
  }) async {
    final server = await HttpServer.bind(InternetAddress.anyIPv4, 0);
    final file = RemoteFile(source);
    final feed = FilmFeed._(server, host, file, mixer);
    try {
      await feed._prepare(audio);
    } on Object {
      await feed.close();
      rethrow;
    }
    server.listen((r) => unawaited(feed._serve(r).catchError((Object _) {})));
    unawaited(feed._produce().catchError((Object _) {}));
    return feed;
  }

  Future<void> close() async {
    _closed = true;
    _continue();
    for (final all in _waiting.values) {
      for (final w in all) {
        w.complete(null);
      }
    }
    _waiting.clear();
    _ready.clear();
    _file.close();
    await _server.close(force: true);
  }

  Future<void> _prepare(int audio) async {
    final head = await _file.peek(0, 12);
    final film = _film = Mp4File.recognizes(head)
        ? await Mp4File.open(_file)
        : await MkvFile.open(_file);
    final picture = film.tracks.where((t) => t.video).firstOrNull;
    final video = picture == null ? null : Mp4Track.video(picture);
    if (video == null) {
      throw MkvException('image ${picture?.codec ?? 'absente'}');
    }
    _tracks.add(video);
    final sounds = film.tracks.where((t) => t.audio).toList();
    if (sounds.isNotEmpty) {
      final chosen = sounds[audio < sounds.length ? audio : 0];
      // Beaucoup de films ont la même langue dans un format plus simple.
      final able = [
        chosen,
        ...sounds.where((t) => t.language == chosen.language),
        ...sounds,
      ].where(Mp4Track.plays).toList();
      // Un Chromecast refuse souvent l'AAC à plus de deux canaux.
      final sound =
          able
              .where((t) => t.language == chosen.language)
              .where((t) => t.channels <= 2 || !t.codec.startsWith('A_AAC'))
              .firstOrNull ??
          able.firstOrNull;
      if (sound == null) throw MkvException('son ${chosen.codec}');
      await for (final block in film.blocks()) {
        if (block.track != sound.number) continue;
        final folded = Mp4Track.folded(sound);
        // Un vrai son d'abord : mieux vaut le 5.1 tel quel que rien.
        if (folded != null &&
            await _mixer?.open(folded.setup, folded.rate, folded.channels) ==
                true &&
            await _mixer?.mix(block.frames) != null) {
          _folded = folded;
        }
        final track = Mp4Track.audio(
          _folded?.stereo ?? sound,
          block.frames.first,
        );
        if (track == null) throw MkvException('son ${sound.codec}');
        _soundStart = block.time;
        _tracks.add(track);
        break;
      }
    }
    _header = Mp4Track.header(_tracks);
    for (final cue in film.cues) {
      if (_starts.isEmpty || cue.time - _starts.last.time >= _seconds) {
        _starts.add(cue);
      }
    }
    film.duration = max(film.duration, _starts.last.time + 1);
  }

  int get _readyBytes => _ready.values.fold(0, (sum, b) => sum + b.length);

  /// Prépare les morceaux dans l'ordre à partir de celui que la télé veut.
  Future<void> _produce() async {
    StreamIterator<MkvBlock>? blocks;
    var held = <MkvBlock>[];
    var at = -1;
    while (!_closed) {
      var next = _wanted;
      while (_ready.containsKey(next)) {
        next++;
      }
      if (next >= count || next > _wanted && _readyBytes >= _maxAhead) {
        final wake = _wake = Completer<void>();
        await wake.future;
        continue;
      }
      try {
        if (blocks == null || at != next) {
          unawaited(blocks?.cancel());
          blocks = StreamIterator(_film.blocks(_starts[next].offset));
          held = [];
        }
        final ts = _ts;
        final (bytes, rest) = await _segment(next, blocks, held);
        if (_closed) return;
        held = rest;
        at = next + 1;
        // Emballé de l'ancienne façon : à refaire.
        if (ts != _ts) continue;
        _ready[next] = bytes;
        for (final w in _waiting.remove(next) ?? const []) {
          w.complete(bytes);
        }
      } on Object {
        // Le relais reprend de lui-même; ici, on redemande.
        blocks = null;
        await Future<void>.delayed(const Duration(seconds: 1));
      }
    }
  }

  /// Le morceau [i], et ce qu'on a déjà lu du suivant : [first] pour lui.
  Future<(Uint8List, List<MkvBlock>)> _segment(
    int i,
    StreamIterator<MkvBlock> blocks,
    List<MkvBlock> first,
  ) async {
    const early = 0.0005;
    final from = _starts[i].time - early;
    final until = i + 1 < count ? _starts[i + 1].time - early : double.infinity;
    final video = _tracks.first;
    final sound = _tracks.elementAtOrNull(1);
    final pictures = <(double, bool, Uint8List)>[];
    final sounds = <Uint8List>[];
    double? soundTime;
    final rest = <MkvBlock>[];
    // Le son est rangé comme dans le fichier : rien n'est perdu ni répété.
    var started = first.isNotEmpty || i == 0;
    final again = first.iterator;
    while (true) {
      final MkvBlock block;
      if (again.moveNext()) {
        block = again.current;
      } else if (await blocks.moveNext()) {
        block = blocks.current;
      } else {
        break;
      }
      if (rest.isNotEmpty) {
        // Des images rangées après l'image complète se montrent avant elle :
        // sans elles, on ne sait pas où ce morceau finit.
        rest.add(block);
        if (block.track == video.source.number &&
            block.time > rest.first.time) {
          break;
        }
        continue;
      }
      if (block.track == video.source.number) {
        if (block.key && block.time >= until) {
          rest.add(block);
          continue;
        }
        if (!started && block.key && block.time >= from) started = true;
        if (started) pictures.add((block.time, block.key, block.frames.first));
      } else if (started && block.track == sound?.source.number) {
        soundTime ??= block.time;
        sounds.addAll(block.frames);
      }
    }
    if (pictures.isEmpty) throw const MkvException('morceau vide');
    final after = rest.where((b) => b.track == video.source.number);
    final end = after.isEmpty
        ? max(duration, pictures.last.$1 + 0.04)
        : after.map((b) => b.time).reduce(min);
    final parts = [
      _pictures(video, pictures, end),
      if (sound != null && soundTime != null)
        _folded == null
            ? _sounds(sound, sounds, soundTime)
            : await _mixed(sound, sounds, soundTime),
    ];
    return (_ts?.segment(parts) ?? Mp4Track.fragment(i, parts), rest);
  }

  /// Un MKV dit quand montrer chaque image, pas quand la décoder : les mêmes
  /// temps remis en ordre conviennent.
  (Mp4Track, int, List<Sample>) _pictures(
    Mp4Track track,
    List<(double, bool, Uint8List)> pictures,
    double end,
  ) {
    int ticks(double time) => (time * track.timescale).round();
    final shown = [for (final p in pictures) ticks(p.$1)];
    final decoded = [...shown]..sort();
    final last = max(decoded.last + 1, ticks(end));
    return (
      track,
      decoded.first,
      [
        for (final (i, p) in pictures.indexed)
          (
            data: p.$3,
            duration:
                (i + 1 < decoded.length ? decoded[i + 1] : last) - decoded[i],
            shift: shown[i] - decoded[i],
            key: p.$2,
          ),
      ],
    );
  }

  /// Un MKV arrondit à la milliseconde : on recale chaque son bout à bout, sinon
  /// la télé en laisse tomber.
  (Mp4Track, int, List<Sample>) _sounds(
    Mp4Track track,
    List<Uint8List> sounds,
    double time,
  ) {
    final length = track.frameLength;
    final index = ((time - _soundStart) * track.timescale / length).round();
    final start = (_soundStart * track.timescale).round() + index * length;
    // Un son AAC commence souvent juste avant zéro, par du silence.
    final early = start < 0 ? (-start / length).ceil() : 0;
    return (
      track,
      start + early * length,
      [
        for (final s in sounds.skip(early))
          (data: s, duration: length, shift: 0, key: true),
      ],
    );
  }

  /// Les mêmes sons, ramenés à deux canaux.
  Future<(Mp4Track, int, List<Sample>)> _mixed(
    Mp4Track track,
    List<Uint8List> sounds,
    double time,
  ) async {
    final folded = _folded!;
    final length = track.frameLength;
    final index = ((time - _soundStart) * track.timescale / length).round();
    // Un saut dans le film : le fil est rompu, la conversion recommence.
    if (index != _mixIn) {
      await _mixer!.open(folded.setup, folded.rate, folded.channels);
      _mixFrom = index;
      _mixOut = 0;
    }
    _mixIn = -1;
    final mixed = await _mixer!.mix(sounds);
    if (mixed == null) throw const MkvException('son 5.1');
    _mixIn = index + sounds.length;
    final first = _mixFrom + _mixOut;
    // Les deux premiers après un départ ne contiennent que le retard.
    var skip = max(0, 2 - _mixOut);
    _mixOut += mixed.length;
    int start(int skip) =>
        (_soundStart * track.timescale).round() +
        (first + skip) * length -
        SoundMixer.delay;
    while (start(skip) < 0) {
      skip++;
    }
    return (
      track,
      start(skip),
      [
        for (final s in mixed.skip(skip))
          (data: s, duration: length, shift: 0, key: true),
      ],
    );
  }

  Future<Uint8List?> _take(int i) async {
    taken = i + 1;
    // Une télé demande parfois deux morceaux de suite. Plus loin que ça, elle a
    // sauté : ce qu'elle attendait avant ne sert plus.
    for (final n in _waiting.keys.where((n) => (n - i).abs() > 2).toList()) {
      for (final w in _waiting.remove(n)!) {
        w.complete(null);
      }
    }
    _wanted = [i, ..._waiting.keys].reduce(min);
    _ready.removeWhere((n, _) => n < _wanted - 1 || n > _wanted + 40);
    if (_ready[i] case final bytes?) {
      _continue();
      return bytes;
    }
    final waiter = Completer<Uint8List?>();
    (_waiting[i] ??= []).add(waiter);
    _continue();
    return waiter.future;
  }

  void _continue() {
    _wake?.complete();
    _wake = null;
  }

  static String _range(MkvTrack video) => switch (video.colors[1]) {
    16 => 'PQ',
    18 => 'HLG',
    _ => 'SDR',
  };

  /// Ce que la télé reçoit, pour comprendre un refus.
  String get format => [
    if (_ts != null) 'TS',
    '${_tracks.first.source.width}x${_tracks.first.source.height}',
    _tracks.first.source.colors[1] == 2 ? '?' : _range(_tracks.first.source),
    ..._tracks.map((t) => t.codec),
    if (_folded case final folded?)
      '${folded.channels} > 2 ch'
    else if (_tracks.length > 1)
      '${_tracks[1].source.channels} ch',
  ].join(' ');

  String get _master {
    final video = _tracks.first.source;
    return [
      '#EXTM3U',
      '#EXT-X-VERSION:7',
      '#EXT-X-INDEPENDENT-SEGMENTS',
      '#EXT-X-STREAM-INF:BANDWIDTH=20000000,'
          'RESOLUTION=${video.width}x${video.height},'
          '${video.pace > 0 ? 'FRAME-RATE=${video.pace.toStringAsFixed(3)},' : ''}'
          // Mieux vaut se taire que de se tromper.
          '${video.colors[1] == 2 ? '' : 'VIDEO-RANGE=${_range(video)},'}'
          'CODECS="${_tracks.map((t) => t.codec).join(',')}"',
      'morceaux.m3u8',
      '',
    ].join('\n');
  }

  String _list({required bool ts}) => [
    '#EXTM3U',
    '#EXT-X-VERSION:${ts ? 6 : 7}',
    '#EXT-X-TARGETDURATION:'
        '${[for (var i = 0; i < count; i++) _length(i)].reduce(max).ceil()}',
    '#EXT-X-PLAYLIST-TYPE:VOD',
    '#EXT-X-MEDIA-SEQUENCE:0',
    if (!ts) '#EXT-X-MAP:URI="debut.mp4"',
    for (var i = 0; i < count; i++) ...[
      '#EXTINF:${_length(i).toStringAsFixed(3)},',
      ts ? '$i.ts' : '$i.m4s',
    ],
    '#EXT-X-ENDLIST',
    '',
  ].join('\n');

  Future<void> _serve(HttpRequest request) async {
    final response = request.response;
    // Le Chromecast lit la vidéo depuis une page web : sans ces en-têtes, il
    // refuse.
    response.headers
      ..set('Access-Control-Allow-Origin', '*')
      ..set('Access-Control-Allow-Headers', '*')
      ..set('Access-Control-Expose-Headers', '*')
      ..set('Cache-Control', 'no-cache');
    if (request.method == 'OPTIONS') return response.close();
    final path = request.uri.pathSegments;
    if (_closed || path.length != 2 || path.first != _token) {
      return _missing(response);
    }
    const playlist = 'application/vnd.apple.mpegurl';
    switch (path.last) {
      case 'film.m3u8':
        return _send(request, playlist, Uint8List.fromList(_master.codeUnits));
      case 'morceaux.m3u8':
        return _send(
          request,
          playlist,
          Uint8List.fromList(_list(ts: false).codeUnits),
        );
      case CastTarget.tsList:
        return _send(
          request,
          playlist,
          Uint8List.fromList(_list(ts: true).codeUnits),
        );
      case 'debut.mp4':
        return _send(request, 'video/mp4', _header);
    }
    final ts = path.last.endsWith('.ts');
    final number = int.tryParse(path.last.split('.').first) ?? -1;
    if (number < 0 || number >= count || ts != (_ts != null)) {
      return _missing(response);
    }
    final bytes = await _take(number);
    if (bytes == null) return _missing(response);
    await _send(request, ts ? 'video/mp2t' : 'video/mp4', bytes);
    // La suite se prépare pendant que la télé joue celui-ci.
    if (_wanted == number) _wanted = number + 1;
    _continue();
  }

  static Future<void> _missing(HttpResponse response) {
    response.statusCode = HttpStatus.notFound;
    return response.close();
  }

  static Future<void> _send(HttpRequest request, String type, Uint8List bytes) {
    final response = request.response;
    response.headers
      ..set('Content-Type', type)
      ..contentLength = bytes.length;
    if (request.method != 'HEAD') response.add(bytes);
    return response.close();
  }
}
