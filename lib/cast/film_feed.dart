import 'dart:async';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'cast_target.dart';
import 'fmp4.dart';
import 'h264.dart';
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
  SoundKind? _folded;

  /// La télé reçoit un son Dolby.
  bool get dolby => _folded == null && _dolby;
  bool _dolby = false;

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

  /// Où la télé commence. Préparé avant qu'elle le demande, et gardé même si
  /// elle regarde d'abord ailleurs.
  int _first = 0;
  bool _begun = false;

  /// Images par seconde, mesurées; zéro si on ne sait pas.
  double _pace = 0;
  bool _eased = false;

  /// Des images sont retirées pour une télé trop lente.
  bool _thinned = false;

  /// La télé abandonne si rien n'arrive pendant quelques secondes : on la fait
  /// patienter avec du vide pendant que son morceau se prépare.
  bool patient = false;
  static const _silence = Duration(seconds: 2);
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

  Uri get uri => Uri.parse('http://$_host:${_server.port}/$_token/$_entry');

  String get _entry {
    if (_ts != null) return CastTarget.tsList;
    return _quiet ? CastTarget.quietList : 'film.m3u8';
  }

  /// Le lecteur d'Apple refuse un film HDR qui n'est pas annoncé. Un Chromecast
  /// peut faire l'inverse : il juge l'annonce sans essayer le film.
  bool _quiet = false;

  /// Une image HEVC ne passe pas dans l'emballage des chaînes en direct.
  bool get hevc => !TsMuxer.takes(_tracks.first);

  /// L'emballage des chaînes en direct, pour les télés qui refusent l'autre.
  TsMuxer? _ts;

  /// Vrai si le film peut encore être emballé autrement.
  bool get canChange => hevc ? _quiet : _ts == null;

  /// Change d'emballage, ou d'annonce en HEVC : [uri] n'est plus la même.
  void change() {
    if (hevc) {
      _quiet = false;
      return;
    }
    _ts = TsMuxer(_tracks.first, _tracks.elementAtOrNull(1));
    _ready.clear();
    _continue();
  }

  /// [audio] est le rang de la piste de son voulue; [simple] convient aux
  /// vieux Chromecast : pas de Dolby, pas plus de 30 images par seconde. Lance [MkvException] si le
  /// film ne peut pas passer.
  static Future<FilmFeed> start(
    Uri source,
    String host, {
    int audio = 0,
    double from = 0,
    bool simple = false,
    bool quiet = false,
    SoundMixer? mixer,
  }) async {
    final server = await HttpServer.bind(InternetAddress.anyIPv4, 0);
    final file = RemoteFile(source);
    final feed = FilmFeed._(server, host, file, mixer);
    try {
      await feed._prepare(audio, simple);
      feed._quiet = quiet && feed.hevc;
      feed._begin(from);
    } on Object {
      await feed.close();
      rethrow;
    }
    server.listen((r) => unawaited(feed._serve(r).catchError((Object _) {})));
    unawaited(feed._produce().catchError((Object _) {}));
    return feed;
  }

  void _begin(double from) {
    final after = _starts.indexWhere((s) => s.time > from);
    _wanted = _first = max(0, (after < 0 ? count : after) - 1);
  }

  /// Attend que la télé puisse commencer sans attendre à son tour.
  Future<void> ready({
    double seconds = 15,
    Duration patience = const Duration(seconds: 45),
  }) async {
    final clock = Stopwatch()..start();
    while (!_closed &&
        reserve < seconds &&
        _readyBytes < _maxAhead &&
        !_ready.containsKey(count - 1) &&
        clock.elapsed < patience) {
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }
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

  Future<void> _prepare(int audio, bool simple) async {
    final head = await _file.peek(0, 12);
    final film = _film = Mp4File.recognizes(head)
        ? await Mp4File.open(_file)
        : await MkvFile.open(_file);
    final picture = film.tracks.where((t) => t.video).firstOrNull;
    var video = picture == null ? null : Mp4Track.video(picture);
    if (video == null) {
      throw MkvException('image ${picture?.codec ?? 'absente'}');
    }
    final times = <double>[];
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
              .where((t) => simple && t.language == chosen.language)
              .where((t) => t.channels <= 2 && t.codec.startsWith('A_AAC'))
              .firstOrNull ??
          able
              .where((t) => t.language == chosen.language)
              .where((t) => t.channels <= 2 || !t.codec.startsWith('A_AAC'))
              .firstOrNull ??
          able.firstOrNull;
      if (sound == null) throw MkvException('son ${chosen.codec}');
      Mp4Track? ready;
      await for (final block in film.blocks()) {
        if (block.track == picture!.number) times.add(block.time);
        if (ready != null && times.length >= _measured) break;
        if (ready != null || block.track != sound.number) continue;
        final dolby = Mp4Track.dolby(sound, block.frames.first);
        _dolby = dolby != null;
        final folded = simple && _dolby ? dolby : Mp4Track.folded(sound);
        // Un vrai son d'abord : mieux vaut le 5.1 tel quel que rien.
        if (folded != null &&
            await _mixer?.open(folded) == true &&
            await _mixer?.mix(block.frames) != null) {
          _folded = folded;
        }
        final track = Mp4Track.audio(
          folded != null && _folded != null
              ? Mp4Track.stereo(sound, folded.rate)
              : sound,
          block.frames.first,
        );
        if (track == null) throw MkvException('son ${sound.codec}');
        _soundStart = block.time;
        ready = track;
      }
      if (ready != null) _tracks.add(ready);
    }
    _pace = _measure(times);
    _thinned = simple && tooFast(picture!, _pace);
    if (easeLevel(picture!, _pace, thinned: _thinned)) {
      _eased = true;
      video = Mp4Track.video(picture)!;
    }
    _tracks.insert(0, video);
    _header = Mp4Track.header(_tracks);
    for (final cue in film.cues) {
      if (_starts.isEmpty || cue.time - _starts.last.time >= _seconds) {
        _starts.add(cue);
      }
    }
    film.duration = max(film.duration, _starts.last.time + 1);
  }

  static const _measured = 30;

  /// Les dernières images lues ne sont pas toutes là : elles ne comptent pas.
  static double _measure(List<double> times) {
    if (times.length < _measured) return 0;
    times.sort();
    const last = _measured - 6;
    final seconds = times[last] - times[0];
    return seconds > 0 ? last / seconds : 0;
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
      _pictures(
        video,
        _thinned ? thinOut(video.source, pictures) : pictures,
        end,
      ),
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
            data: _eased && p.$2 ? easePicture(track.source, p.$3) : p.$3,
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
    final index = ((time - _soundStart) * track.timescale / folded.frames)
        .round();
    // Un saut dans le film : le fil est rompu, la conversion recommence.
    if (index != _mixIn) {
      await _mixer!.open(folded);
      _mixFrom = index;
      _mixOut = 0;
    }
    _mixIn = -1;
    final mixed = await _mixer!.mix(sounds);
    if (mixed == null) throw const MkvException('son 5.1');
    _mixIn = index + sounds.length;
    final first = _mixFrom * folded.frames + _mixOut * length;
    // Les deux premiers après un départ ne contiennent que le retard.
    var skip = max(0, 2 - _mixOut);
    _mixOut += mixed.length;
    int start(int skip) =>
        (_soundStart * track.timescale).round() +
        first +
        skip * length -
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
    if (i >= _first) _begun = true;
    _ready.removeWhere(
      (n, _) =>
          (n < _wanted - 1 || n > _wanted + 40) &&
          (_begun || n < _first || n > _first + 2),
    );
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
    if (_quiet) 'sobre',
    '${_tracks.first.source.width}x${_tracks.first.source.height}',
    _tracks.first.source.colors[1] == 2 ? '?' : _range(_tracks.first.source),
    if (_pace > 0) '${_pace.round()}${_thinned ? ' > 30' : ''} i/s',
    ..._tracks.map((t) => t.codec),
    if (_folded case final folded?)
      '${folded.kind == 'aac' ? '' : '${folded.kind} '}${folded.channels} > 2 ch'
    else if (_tracks.length > 1)
      '${_tracks[1].source.channels} ch',
  ].join(' ');

  String _master({required bool quiet}) {
    final video = _tracks.first.source;
    return [
      '#EXTM3U',
      '#EXT-X-VERSION:7',
      '#EXT-X-INDEPENDENT-SEGMENTS',
      '#EXT-X-STREAM-INF:BANDWIDTH=20000000,'
          'RESOLUTION=${video.width}x${video.height},'
          '${video.pace > 0 && !quiet ? 'FRAME-RATE=${video.pace.toStringAsFixed(3)},' : ''}'
          // Mieux vaut se taire que de se tromper.
          '${video.colors[1] == 2 || quiet ? '' : 'VIDEO-RANGE=${_range(video)},'}'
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
      case 'film.m3u8' || CastTarget.quietList:
        final quiet = path.last == CastTarget.quietList;
        return _send(
          request,
          playlist,
          Uint8List.fromList(_master(quiet: quiet).codeUnits),
        );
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
    final type = ts ? 'video/mp2t' : 'video/mp4';
    final taking = _take(number);
    if (patient && request.method == 'GET') {
      await Future.any([taking, Future<void>.delayed(_silence)]);
      if (!_ready.containsKey(number)) {
        response
          ..bufferOutput = false
          ..headers.set('Content-Type', type);
        var here = false;
        final done = taking.then((_) => here = true);
        while (!here) {
          response.add(ts ? _emptyPacket : _emptyBox);
          await Future.any([done, Future<void>.delayed(_silence)]);
        }
      }
    }
    final bytes = await taking;
    if (response.bufferOutput) {
      if (bytes == null) return _missing(response);
      await _send(request, type, bytes);
    } else {
      if (bytes != null) response.add(bytes);
      await response.close();
    }
    // La suite se prépare pendant que la télé joue celui-ci.
    if (_wanted == number) _wanted = number + 1;
    _continue();
  }

  /// Du vide que les lecteurs sautent : une boîte « free », un paquet nul.
  static final _emptyBox = Uint8List.fromList([
    0, 0, 0, 8, 0x66, 0x72, 0x65, 0x65, //
  ]);
  static final _emptyPacket = Uint8List(188)
    ..fillRange(0, 188, 0xFF)
    ..setAll(0, [0x47, 0x1F, 0xFF, 0x10]);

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
