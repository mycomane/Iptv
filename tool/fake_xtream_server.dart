// Faux serveur Xtream Codes pour le développement et les tests.
//
//   dart run tool/fake_xtream_server.dart <fichier.ts> <débit en octets/s> \
//     [port] [chaînes en plus] [film.mkv] [titres en plus]
//
// Les flux /live avancent à la vitesse réelle, comme un vrai direct : un client
// qui se reconnecte reprend au présent et perd ce qui a passé entre-temps.
// GET /_control?mode=close|stall|refuse|burst&seconds=N simule une panne, et
// mode=slow&id=101&seconds=40 ne laisse passer que 40 % du débit d'une chaîne.
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

class FakeXtreamServer {
  FakeXtreamServer._(this._server, this._ts, this.bytesPerSecond);

  static const username = 'demo';
  static const password = 'secret';
  static const _packet = 188;

  final HttpServer _server;
  final Uint8List? _ts;
  final int bytesPerSecond;
  final _clock = Stopwatch()..start();

  int maxConnections = 1;

  /// Chaînes ajoutées pour imiter un gros fournisseur.
  int extraChannels = 0;
  int burstSeconds = 0;

  /// Part du débit que la connexion laisse passer, par numéro de chaîne.
  final Map<int, double> throughput = {};

  /// Chaînes que le serveur refuse.
  final Set<int> dead = {};

  /// Fichier servi pour tous les films et épisodes.
  Uint8List? file;

  /// Octets par seconde des fichiers; 0 : aussi vite que possible.
  int fileRate = 0;

  /// Titres ajoutés pour imiter un gros fournisseur.
  int extraTitles = 0;

  /// Un épisode s'ajoute à chaque série dès qu'on en a regardé une.
  bool growing = false;
  bool _grown = false;

  int openLive = 0;
  int peakLive = 0;
  final List<String> requests = [];
  String _outage = '';
  DateTime _outageEnd = DateTime(0);

  int get port => _server.port;

  static Future<FakeXtreamServer> start({
    Uint8List? ts,
    int bytesPerSecond = 0,
    int port = 0,
  }) async {
    final server = await HttpServer.bind(InternetAddress.anyIPv4, port);
    final fake = FakeXtreamServer._(server, ts, bytesPerSecond);
    server.listen((r) => fake._handle(r).catchError((Object _) {}));
    return fake;
  }

  static int get _hour =>
      DateTime.now().millisecondsSinceEpoch ~/ 3600000 * 3600;

  Future<void> stop() => _server.close(force: true);

  void outage(String mode, int seconds) {
    _outage = mode;
    _outageEnd = DateTime.now().add(Duration(seconds: seconds));
  }

  String get _currentOutage =>
      DateTime.now().isBefore(_outageEnd) ? _outage : '';

  Future<void> _handle(HttpRequest request) async {
    final uri = request.uri;
    final response = request.response;
    if (uri.path == '/_control') {
      final mode = uri.queryParameters['mode']!;
      final seconds = int.parse(uri.queryParameters['seconds']!);
      switch (mode) {
        case 'burst':
          burstSeconds = seconds;
        case 'slow':
          // Ici, `seconds` est le pourcentage du débit de la chaîne `id`.
          throughput[int.parse(uri.queryParameters['id']!)] = seconds / 100;
        default:
          outage(mode, seconds);
      }
      return response.close();
    }
    requests.add(uri.path);
    if (uri.path == '/player_api.php') return _api(uri, response);
    if (uri.path.startsWith('/3/')) {
      response.headers.contentType = ContentType.json;
      response.write(jsonEncode(tmdb(uri)));
      return response.close();
    }
    if (uri.path.startsWith('/art/')) {
      response.headers.contentType = ContentType('image', 'png');
      response.add(_art(uri.path));
      return response.close();
    }
    if (uri.path.startsWith('/live/$username/$password/')) {
      final id = int.tryParse(uri.pathSegments.last.split('.').first);
      if (dead.contains(id)) {
        response.statusCode = HttpStatus.notFound;
        return response.close();
      }
      return _live(response, id ?? 0);
    }
    if (uri.path.startsWith('/movie/$username/$password/') ||
        uri.path.startsWith('/series/$username/$password/')) {
      _grown |= growing && uri.path.startsWith('/series/');
      return _file(request);
    }
    response.statusCode = HttpStatus.notFound;
    return response.close();
  }

  /// Un film : une seule connexion à la fois, et on peut demander la suite.
  Future<void> _file(HttpRequest request) async {
    final response = request.response;
    final bytes = file!;
    if (_currentOutage == 'refuse' || openLive >= maxConnections) {
      response.statusCode = HttpStatus.forbidden;
      return response.close();
    }
    final range = request.headers.value(HttpHeaders.rangeHeader);
    final from = int.parse(
      RegExp(r'bytes=(\d+)-').firstMatch(range ?? '')?[1] ?? '0',
    );
    final socket = await response.detachSocket(writeHeaders: false);
    if (_currentOutage == 'close') return socket.destroy();
    openLive++;
    if (openLive > peakLive) peakLive = openLive;
    var gone = false;
    socket.listen(
      (_) {},
      onDone: () => gone = true,
      onError: (_) => gone = true,
    );
    unawaited(socket.done.catchError((_) {}).whenComplete(() => gone = true));
    try {
      socket.write(
        'HTTP/1.1 206 Partial Content\r\nContent-Type: video/x-matroska\r\n'
        'Content-Range: bytes $from-${bytes.length - 1}/${bytes.length}\r\n'
        'Content-Length: ${bytes.length - from}\r\nConnection: close\r\n\r\n',
      );
      for (var at = from; at < bytes.length && !gone;) {
        // Relu à chaque pas : un essai peut changer le débit en route.
        final step = fileRate == 0 ? 256 * 1024 : fileRate ~/ 10;
        if (_currentOutage == 'close') break;
        if (_currentOutage != 'stall') {
          final end = at + step < bytes.length ? at + step : bytes.length;
          socket.add(Uint8List.sublistView(bytes, at, end));
          at = end;
          await socket.flush();
        }
        if (fileRate > 0 || _currentOutage == 'stall') {
          await Future<void>.delayed(const Duration(milliseconds: 100));
        }
      }
      if (!gone) await socket.close();
    } on Object {
      // Client parti.
    } finally {
      openLive--;
      socket.destroy();
    }
  }

  /// Réponses de la même forme que celles de TMDB, sur les titres d'ici.
  static Object tmdb(Uri uri) {
    final path = uri.pathSegments.skip(1).toList();
    final movie = path.contains('movie');
    Map<String, Object?> title(int i) => {
      'id': i,
      movie ? 'title' : 'name': '${movie ? 'Film' : 'Série'} numéro $i',
      movie ? 'release_date' : 'first_air_date': movie
          ? '${1990 + i % 35}-11-13'
          : '',
    };
    return switch (path) {
      ['trending', ...] => {
        'results': [for (var i = 0; i < 12; i++) title(i)],
      },
      ['discover', _] => {
        'results': [for (var i = 20; i > 8; i--) title(i)],
      },
      ['search', _] => {
        'results': [
          title(
            int.parse(
              RegExp(r'\d+').firstMatch(uri.queryParameters['query']!)![0]!,
            ),
          ),
        ],
      },
      ['tv', _, 'season', final season] => {
        'episodes': [
          for (var e = 1; e <= 3; e++)
            {
              'episode_number': e,
              'name': 'Le grand départ $e',
              'overview':
                  'Un épisode où tout le monde part loin et revient changé, '
                  'sauf une personne qui ne dit pas pourquoi. ',
              'still_path': '/still$season$e.png',
              'runtime': 42,
            },
        ],
      },
      _ => {
        ...title(int.parse(path[1])),
        'overview':
            'À peine sorti de prison après vingt-cinq ans, un homme est envoyé '
            'dans une petite ville où personne ne le connaît. Il y bâtit une '
            'nouvelle famille, une affaire à la fois, pendant que son passé '
            'le rattrape. Un résumé assez long pour dépasser trois lignes sur '
            'la télé comme sur l’iPhone.',
        'vote_average': 8.3,
        'vote_count': 900,
        'runtime': 104,
        'backdrop_path': '/fond.png',
        'origin_country': ['US'],
        'genres': [
          {'name': 'Crime'},
          {'name': 'Drame'},
        ],
        'created_by': [
          {'name': 'Camille Roy'},
        ],
        'credits': {
          'cast': [
            for (final (i, name) in const [
              'Alex Tremblay',
              'Dominique Gagnon-Lavoie',
              'Claude Bouchard',
              'Sacha Côté',
              'Maxime Fortin',
              'Andrea Morin',
              'Charlie Pelletier',
              'Noa Girard',
              'Sam Ouellet',
              'Lou Bergeron',
            ].indexed)
              {
                'name': name,
                'character': 'Le rôle ${i + 1}',
                'profile_path': i == 3 ? null : '/visage$i.png',
              },
          ],
          'crew': [
            {'name': 'Camille Roy', 'job': 'Director'},
          ],
        },
        'images': {
          'backdrops': [
            for (var i = 0; i < 6; i++)
              {'file_path': '/fond$i.png', 'iso_639_1': null},
          ],
          'posters': [
            {'file_path': '/affiche.png', 'iso_639_1': null},
          ],
        },
        'recommendations': {
          'results': [for (var i = 20; i < 30; i++) title(i)],
        },
        'content_ratings': {
          'results': [
            {'iso_3166_1': 'CA', 'rating': '18+'},
          ],
        },
        'release_dates': {
          'results': [
            {
              'iso_3166_1': 'CA',
              'release_dates': [
                {'certification': '13+'},
              ],
            },
          ],
        },
      },
    };
  }

  /// Une image inventée : des dunes sous un ciel, aux couleurs tirées du nom.
  static Uint8List _art(String path) {
    final tall = path.contains('affiche') || path.contains('visage');
    final (width, height) = tall ? (240, 360) : (480, 270);
    final seed = path.codeUnits.fold(7, (a, b) => (a * 31 + b) & 0xFFFFFF);
    int tint(int shift) => 60 + (seed >> shift) % 150;
    final rows = BytesBuilder();
    for (var y = 0; y < height; y++) {
      rows.addByte(0);
      for (var x = 0; x < width; x++) {
        final dune = height * (0.6 + 0.1 * sin(x / width * 6 + seed % 7));
        final light = y < dune ? 0.5 + 0.5 * y / dune : 0.35;
        for (final shift in [0, 5, 11]) {
          rows.addByte((tint(shift) * light).round());
        }
      }
    }
    final png = BytesBuilder()
      ..add(const [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]);
    void chunk(String name, List<int> data) {
      final body = [...name.codeUnits, ...data];
      png
        ..add(_int32(data.length))
        ..add(body)
        ..add(_int32(_crc(body)));
    }

    chunk('IHDR', [..._int32(width), ..._int32(height), 8, 2, 0, 0, 0]);
    chunk('IDAT', zlib.encode(rows.takeBytes()));
    chunk('IEND', const []);
    return png.takeBytes();
  }

  static List<int> _int32(int n) => [
    for (final shift in [24, 16, 8, 0]) n >> shift & 0xFF,
  ];

  static int _crc(List<int> data) {
    var crc = 0xFFFFFFFF;
    for (final byte in data) {
      crc ^= byte;
      for (var i = 0; i < 8; i++) {
        crc = crc.isOdd ? crc >> 1 ^ 0xEDB88320 : crc >> 1;
      }
    }
    return crc ^ 0xFFFFFFFF;
  }

  Map<String, Object?> _movie(int i) => {
    'stream_id': 5000 + i,
    'name': 'FR - Film numéro $i',
    'category_id': '${10 + i % 5}',
    'container_extension': 'mkv',
    'stream_icon': i.isEven ? 'http://127.0.0.1:$port/poster.png' : '',
    'added': '${1700000000 + i}',
    'year': '${1990 + i % 35}',
  };

  Map<String, Object?> _series(int i) => {
    'series_id': '${7000 + i}',
    'name': 'Série numéro $i',
    'category_id': 20 + i % 5,
    'cover': null,
    'last_modified': '${1700000000 + i}',
    'releaseDate': '2019-03-02',
  };

  Future<void> _api(Uri uri, HttpResponse response) {
    final q = uri.queryParameters;
    final ok = q['username'] == username && q['password'] == password;
    final Object body = switch (q['action']) {
      _ when !ok => {
        'user_info': {'auth': 0},
      },
      // Types volontairement mélangés : les vrais serveurs le font.
      'get_live_categories' => [
        {'category_id': '1', 'category_name': 'Sports', 'parent_id': 0},
        {'category_id': 2, 'category_name': 'Nouvelles', 'parent_id': 0},
      ],
      'get_short_epg' => {
        'epg_listings': [
          for (var i = 0; i < 6; i++)
            {
              'title': base64.encode(
                utf8.encode('Émission ${q['stream_id']}-$i'),
              ),
              'start_timestamp': '${_hour + i * 3600}',
              'stop_timestamp': '${_hour + (i + 1) * 3600}',
            },
        ],
      },
      'get_live_streams' => [
        {
          'num': 1,
          'name': 'CA: Test Sports 4K',
          'stream_id': 101,
          'stream_icon': '',
          'epg_channel_id': 'test.ca',
          'category_id': '1',
        },
        {
          'num': '2',
          'name': 'CA: Test Sports HD',
          'stream_id': '102',
          'stream_icon': null,
          'epg_channel_id': null,
          'category_id': 1,
        },
        for (var i = 0; i < extraChannels; i++)
          {
            'num': i + 3,
            'name': 'FR: Chaîne ${i ~/ 4} ${['4K', 'UHD', 'FHD', 'HD'][i % 4]}',
            'stream_id': 1000 + i,
            'stream_icon': '',
            'epg_channel_id': 'chaine${i ~/ 4}.fr',
            'category_id': '2',
          },
      ],
      'get_vod_categories' || 'get_series_categories' => [
        for (var i = 10; i < 25; i++)
          {'category_id': '$i', 'category_name': 'Catégorie $i'},
      ],
      'get_vod_streams' => [
        for (var i = 0; i < 40 + extraTitles; i++) _movie(i),
      ],
      'get_series' => [for (var i = 0; i < 40 + extraTitles; i++) _series(i)],
      'get_vod_info' => {
        'info': {
          'plot':
              'Un résumé assez long pour remplir deux ou trois lignes. ' * 4,
          'genre': 'Drame',
          'duration_secs': 5400,
          'video': {'codec_name': 'hevc', 'width': 3840},
          'audio': {
            'codec_name': 'eac3',
            'channels': 6,
            'tags': {'language': 'eng'},
          },
        },
      },
      'get_series_info' => {
        'info': {'plot': 'Des gens vivent des choses.'},
        'episodes': {
          for (var s = 1; s <= 2; s++)
            '$s': [
              for (var e = 1; e <= (_grown && s == 2 ? 4 : 3); e++)
                {
                  'id': '${9000 + s * 10 + e}',
                  'episode_num': '$e',
                  'season': s,
                  'title': 'FR - Série 4K (2022) - S0${s}E0$e - Le titre $e',
                  'container_extension': 'mkv',
                  'info': {'duration_secs': 2520},
                },
            ],
        },
      },
      _ => {
        'user_info': {
          'auth': 1,
          'status': 'Active',
          'exp_date': '1893456000',
          'max_connections': '$maxConnections',
          'active_cons': openLive,
        },
        'server_info': {'url': 'localhost', 'port': '$port'},
      },
    };
    response.headers.contentType = ContentType.json;
    response.write(jsonEncode(body));
    return response.close();
  }

  Future<void> _live(HttpResponse response, int id) async {
    final ts = _ts!;
    if (_currentOutage == 'refuse' || openLive >= maxConnections) {
      response.statusCode = HttpStatus.forbidden;
      return response.close();
    }
    final socket = await response.detachSocket(writeHeaders: false);
    if (_currentOutage == 'close') return socket.destroy();
    openLive++;
    if (openLive > peakLive) peakLive = openLive;
    // Sans lecture, Dart ne remarque pas le départ du client.
    var gone = false;
    socket.listen(
      (_) {},
      onDone: () => gone = true,
      onError: (_) => gone = true,
    );
    unawaited(socket.done.catchError((_) {}).whenComplete(() => gone = true));
    try {
      socket.write(
        'HTTP/1.1 200 OK\r\nContent-Type: video/mp2t\r\n'
        'Connection: close\r\n\r\n',
      );
      var sent = _livePosition() - burstSeconds * bytesPerSecond ~/ _packet;
      if (sent < 0) sent = 0;
      while (!gone) {
        if (_currentOutage == 'close') break;
        if (_currentOutage != 'stall') {
          var target = _livePosition();
          if (throughput[id] case final share?) {
            final allowed = bytesPerSecond * share ~/ 10 ~/ _packet;
            if (target > sent + allowed) target = sent + allowed;
          }
          while (sent < target) {
            final index = sent % (ts.length ~/ _packet) * _packet;
            final wanted = (target - sent) * _packet;
            final end = index + wanted < ts.length ? index + wanted : ts.length;
            socket.add(Uint8List.sublistView(ts, index, end));
            sent += (end - index) ~/ _packet;
          }
          await socket.flush();
        }
        await Future<void>.delayed(const Duration(milliseconds: 100));
      }
    } on Object {
      // Client parti.
    } finally {
      openLive--;
      socket.destroy();
    }
  }

  /// Position du direct, en paquets TS depuis le démarrage.
  int _livePosition() =>
      _clock.elapsedMilliseconds * bytesPerSecond ~/ 1000 ~/ _packet;
}

Future<void> main(List<String> args) async {
  final server =
      await FakeXtreamServer.start(
          ts: await File(args[0]).readAsBytes(),
          bytesPerSecond: int.parse(args[1]),
          port: args.length > 2 ? int.parse(args[2]) : 8080,
        )
        ..growing = true;
  if (args.length > 3) server.extraChannels = int.parse(args[3]);
  if (args.length > 4) server.file = await File(args[4]).readAsBytes();
  if (args.length > 5) server.extraTitles = int.parse(args[5]);
  stdout.writeln(
    'http://localhost:${server.port}  '
    '${FakeXtreamServer.username} / ${FakeXtreamServer.password}',
  );
}
