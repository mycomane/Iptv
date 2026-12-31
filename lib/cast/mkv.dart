import 'dart:async';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

/// Lit un fichier distant à l'endroit voulu, avec une seule connexion : lire la
/// suite continue la même.
class RemoteFile {
  RemoteFile(this.uri);

  final Uri uri;
  final _client = HttpClient();
  StreamIterator<List<int>>? _stream;

  /// Où en est la connexion, et ce qui est reçu sans être encore lu.
  int _at = 0;
  var _buffer = Uint8List(0);
  int _used = 0;

  /// Sauter plus loin que ça coûte plus cher que de redemander.
  static const _maxSkip = 1024 * 1024;

  int get _left => _buffer.length - _used;

  /// Moins de [length] octets seulement à la fin du fichier.
  Future<Uint8List> read(int offset, int length) async {
    if (_stream == null || offset < _at || offset - _at > _maxSkip) {
      await _open(offset);
    }
    while (_at < offset) {
      if (_left == 0 && !await _more()) return Uint8List(0);
      final skipped = min(offset - _at, _left);
      _used += skipped;
      _at += skipped;
    }
    final out = Uint8List(length);
    var filled = 0;
    while (filled < length) {
      if (_left == 0 && !await _more()) {
        return Uint8List.sublistView(out, 0, filled);
      }
      final taken = min(length - filled, _left);
      out.setRange(filled, filled + taken, _buffer, _used);
      filled += taken;
      _used += taken;
      _at += taken;
    }
    return out;
  }

  /// Comme [read], sans avancer : relire en arrière coûterait une connexion.
  Future<Uint8List> peek(int offset, int length) async {
    final bytes = await read(offset, length);
    _at -= bytes.length;
    if (_used >= bytes.length) {
      _used -= bytes.length;
    } else {
      _buffer = Uint8List.fromList([
        ...bytes,
        ...Uint8List.sublistView(_buffer, _used),
      ]);
      _used = 0;
    }
    return bytes;
  }

  /// Connexions ouvertes jusqu'ici.
  int opened = 0;

  Future<bool> _more() async {
    if (!await _stream!.moveNext()) return false;
    _buffer = Uint8List.fromList(_stream!.current);
    _used = 0;
    return true;
  }

  Future<void> _open(int offset) async {
    opened++;
    unawaited(_stream?.cancel());
    _stream = null;
    final request = await _client.getUrl(uri);
    request.headers.set(HttpHeaders.rangeHeader, 'bytes=$offset-');
    final response = await request.close();
    _stream = StreamIterator(response);
    _buffer = Uint8List(0);
    _used = 0;
    _at = offset;
  }

  void close() => _client.close(force: true);
}

/// Une piste d'un film.
class MkvTrack {
  int number = 0;
  int type = 0;
  String codec = '';
  String? language;
  Uint8List private = Uint8List(0);
  int width = 0;
  int height = 0;
  double rate = 0;

  /// Images par seconde, si le fichier le dit.
  double pace = 0;

  /// Couleurs selon la norme : primaires, courbe, matrice. La courbe 16 est le
  /// HDR10, la 18 le HLG.
  List<int> colors = [2, 2, 2];
  bool fullRange = false;

  /// Avance à retirer des temps, en secondes.
  double delay = 0;
  int channels = 2;

  /// Début de chaque image retiré du fichier pour gagner de la place.
  Uint8List prefix = Uint8List(0);

  /// Chaque image est compressée comme un fichier zip.
  bool zipped = false;

  /// Compressée d'une façon qu'on ne sait pas défaire.
  bool packed = false;

  bool get video => type == 1;
  bool get audio => type == 2;
}

typedef MkvBlock = ({int track, double time, bool key, List<Uint8List> frames});

/// Un endroit où on peut commencer : une image complète.
typedef MkvCue = ({double time, int offset});

/// Le fichier n'est pas un MKV qu'on sait découper.
class MkvException implements Exception {
  const MkvException(this.why);
  final String why;
  @override
  String toString() => why;
}

/// Un film qu'on sait lire image par image.
abstract interface class FilmFile {
  List<MkvTrack> get tracks;
  List<MkvCue> get cues;

  /// En secondes.
  abstract double duration;

  /// Les images et les sons à partir de [offset], dans l'ordre du fichier.
  Stream<MkvBlock> blocks([int? offset]);
}

/// L'essentiel d'un fichier Matroska : ses pistes, sa durée et ses index.
class MkvFile implements FilmFile {
  MkvFile._(this._file);

  final RemoteFile _file;
  @override
  final tracks = <MkvTrack>[];
  @override
  final cues = <MkvCue>[];

  @override
  double duration = 0;
  double _scale = 0.001;
  int _firstCluster = -1;

  static const _segment = 0x18538067;
  static const _cluster = 0x1F43B675;
  static const _cues = 0x1C53BB6B;
  static const _tracks = 0x1654AE6B;
  static const _info = 0x1549A966;
  static const _seekHead = 0x114D9B74;

  /// Une partie plus grosse que ça n'est pas un en-tête.
  static const _maxPart = 32 * 1024 * 1024;

  static Future<MkvFile> open(RemoteFile file) async {
    final mkv = MkvFile._(file);
    await mkv._read();
    return mkv;
  }

  Future<void> _read() async {
    final ebml = await _header(0);
    if (ebml == null || ebml.id != 0x1A45DFA3) {
      throw const MkvException('pas un MKV');
    }
    final segment = await _header(ebml.body + ebml.size);
    if (segment == null || segment.id != _segment) {
      throw const MkvException('MKV sans contenu');
    }
    final base = segment.body;
    int? cuesAt;
    Uint8List? cueBytes;
    var at = base;
    while (true) {
      final part = await _header(at);
      if (part == null) break;
      if (part.id == _cluster) {
        _firstCluster = at;
        break;
      }
      if (part.size < 0) throw const MkvException('MKV illisible');
      Future<Uint8List> body() {
        if (part.size > _maxPart) throw const MkvException('MKV illisible');
        return _file.read(part.body, part.size);
      }

      switch (part.id) {
        case _info:
          _readInfo(await body());
        case _tracks:
          _readTracks(await body());
        case _cues:
          cueBytes = await body();
        case _seekHead:
          for (final seek in _children(await body())) {
            final parts = {
              for (final p in _children(seek.data)) p.id: _uint(p.data),
            };
            if (parts[0x53AB] == _cues && parts[0x53AC] != null) {
              cuesAt = base + parts[0x53AC]!;
            }
          }
      }
      at = part.body + part.size;
    }
    if (cueBytes == null && cuesAt != null) {
      final part = await _header(cuesAt);
      if (part != null && part.id == _cues && part.size <= _maxPart) {
        cueBytes = await _file.read(part.body, part.size);
      }
    }
    if (cueBytes == null) throw const MkvException('MKV sans index');
    _readCues(cueBytes, base);
    if (cues.isEmpty) throw const MkvException('MKV sans index');
  }

  void _readInfo(Uint8List body) {
    double? length;
    for (final p in _children(body)) {
      if (p.id == 0x2AD7B1) _scale = _uint(p.data) / 1e9;
      if (p.id == 0x4489) length = _float(p.data);
    }
    duration = (length ?? 0) * _scale;
  }

  void _readTracks(Uint8List body) {
    for (final entry in _children(body).where((p) => p.id == 0xAE)) {
      final track = MkvTrack();
      for (final p in _children(entry.data)) {
        switch (p.id) {
          case 0xD7:
            track.number = _uint(p.data);
          case 0x83:
            track.type = _uint(p.data);
          case 0x86:
            track.codec = String.fromCharCodes(p.data).replaceAll('\x00', '');
          case 0x22B59C:
            track.language = String.fromCharCodes(p.data);
          case 0x23E383:
            final length = _uint(p.data);
            if (track.video && length > 0) track.pace = 1e9 / length;
          case 0x56AA:
            track.delay = _uint(p.data) / 1e9;
          case 0x63A2:
            track.private = p.data;
          case 0xE0:
            for (final v in _children(p.data)) {
              if (v.id == 0xB0) track.width = _uint(v.data);
              if (v.id == 0xBA) track.height = _uint(v.data);
              if (v.id == 0x55B0) _readColors(track, v.data);
            }
          case 0xE1:
            for (final a in _children(p.data)) {
              if (a.id == 0xB5) track.rate = _float(a.data);
              if (a.id == 0x9F) track.channels = _uint(a.data);
            }
          case 0x6D80:
            _readEncodings(track, p.data);
        }
      }
      tracks.add(track);
    }
  }

  static void _readColors(MkvTrack track, Uint8List body) {
    for (final c in _children(body)) {
      if (c.id == 0x55BB) track.colors[0] = _uint(c.data);
      if (c.id == 0x55BA) track.colors[1] = _uint(c.data);
      if (c.id == 0x55B1) track.colors[2] = _uint(c.data);
      if (c.id == 0x55B9) track.fullRange = _uint(c.data) == 2;
    }
  }

  static void _readEncodings(MkvTrack track, Uint8List body) {
    for (final encoding in _children(body)) {
      var known = false;
      for (final p in _children(encoding.data).where((p) => p.id == 0x5034)) {
        var algorithm = 0;
        for (final c in _children(p.data)) {
          if (c.id == 0x4254) algorithm = _uint(c.data);
          if (c.id == 0x4255) track.prefix = c.data;
        }
        track.zipped = algorithm == 0;
        known = algorithm == 3 || track.zipped;
      }
      if (!known) track.packed = true;
    }
  }

  void _readCues(Uint8List body, int base) {
    final video = tracks.where((t) => t.video).firstOrNull?.number;
    for (final point in _children(body).where((p) => p.id == 0xBB)) {
      double? time;
      int? offset;
      for (final p in _children(point.data)) {
        if (p.id == 0xB3) time = _uint(p.data) * _scale;
        if (p.id != 0xB7) continue;
        final parts = {for (final c in _children(p.data)) c.id: _uint(c.data)};
        if (parts[0xF7] == video && parts[0xF1] != null) {
          offset = base + parts[0xF1]!;
        }
      }
      if (time == null || offset == null) continue;
      if (cues.isEmpty || time > cues.last.time) {
        cues.add((time: time, offset: offset));
      }
    }
  }

  /// Les images et les sons à partir de [offset], dans l'ordre du fichier.
  @override
  Stream<MkvBlock> blocks([int? offset]) async* {
    final byNumber = {for (final t in tracks) t.number: t};
    var at = offset ?? _firstCluster;
    var clusterTime = 0;
    while (true) {
      final part = await _header(at);
      if (part == null) return;
      switch (part.id) {
        case _cluster || 0xA0:
          // On entre dedans : la suite est à l'intérieur.
          if (part.id == _cluster) {
            at = part.body;
            continue;
          }
          final group = _children(await _file.read(part.body, part.size));
          final block = group.where((p) => p.id == 0xA1).firstOrNull;
          if (block != null) {
            final key = !group.any((p) => p.id == 0xFB);
            final parsed = _block(block.data, clusterTime, byNumber, key);
            if (parsed != null) yield parsed;
          }
        case 0xE7:
          clusterTime = _uint(await _file.read(part.body, part.size));
        case 0xA3:
          final data = await _file.read(part.body, part.size);
          if (data.length < part.size) return;
          final parsed = _block(data, clusterTime, byNumber, null);
          if (parsed != null) yield parsed;
        default:
          if (part.size < 0) return;
      }
      at = part.body + part.size;
    }
  }

  MkvBlock? _block(
    Uint8List data,
    int clusterTime,
    Map<int, MkvTrack> byNumber,
    bool? key,
  ) {
    final (number, size) = _vint(data, 0);
    if (data.length < size + 3) return null;
    final track = byNumber[number];
    if (track == null) return null;
    final offset = ByteData.sublistView(data).getInt16(size);
    final flags = data[size + 2];
    final frames = _frames(data, size + 3, flags >> 1 & 3);
    return (
      track: number,
      time: (clusterTime + offset) * _scale - track.delay,
      key: key ?? flags & 0x80 != 0,
      frames: track.zipped
          ? [for (final f in frames) Uint8List.fromList(zlib.decode(f))]
          : track.prefix.isEmpty
          ? frames
          : [
              for (final f in frames)
                Uint8List.fromList([...track.prefix, ...f]),
            ],
    );
  }

  /// Un bloc peut contenir plusieurs sons de suite.
  static List<Uint8List> _frames(Uint8List data, int start, int lacing) {
    if (lacing == 0) return [Uint8List.sublistView(data, start)];
    var at = start;
    final count = data[at++] + 1;
    final sizes = <int>[];
    if (lacing == 1) {
      for (var i = 0; i < count - 1; i++) {
        var size = 0;
        int byte;
        do {
          size += byte = data[at++];
        } while (byte == 255);
        sizes.add(size);
      }
    } else if (lacing == 3) {
      for (var i = 0; i < count - 1; i++) {
        final (value, length) = _vint(data, at);
        at += length;
        sizes.add(
          i == 0 ? value : sizes.last + value - ((1 << (7 * length - 1)) - 1),
        );
      }
    } else {
      sizes.addAll(List.filled(count - 1, (data.length - at) ~/ count));
    }
    final frames = <Uint8List>[];
    for (final size in sizes) {
      if (size < 0 || at + size > data.length) return frames;
      frames.add(Uint8List.sublistView(data, at, at += size));
    }
    return frames..add(Uint8List.sublistView(data, at));
  }

  Future<({int id, int body, int size})?> _header(int at) async {
    final bytes = await _file.peek(at, 12);
    if (bytes.length < 2 || bytes[0] == 0) return null;
    final idLength = _length(bytes[0]);
    if (idLength > 4 || bytes.length < idLength + 1) return null;
    var id = 0;
    for (var i = 0; i < idLength; i++) {
      id = id << 8 | bytes[i];
    }
    if (bytes.length < idLength + _length(bytes[idLength])) return null;
    final (size, length) = _vint(bytes, idLength);
    // Tout à un : taille inconnue, comme dans un direct enregistré.
    final unknown = size == (1 << (7 * length)) - 1;
    return (id: id, body: at + idLength + length, size: unknown ? -1 : size);
  }

  static int _length(int first) => first == 0 ? 9 : 9 - first.bitLength;

  static (int, int) _vint(Uint8List data, int at) {
    final length = min(8, _length(data[at]));
    var value = data[at] & (0xFF >> length);
    for (var i = 1; i < length; i++) {
      value = value << 8 | data[at + i];
    }
    return (value, length);
  }

  static List<({int id, Uint8List data})> _children(Uint8List body) {
    final out = <({int id, Uint8List data})>[];
    var at = 0;
    while (at < body.length && body[at] != 0) {
      final idLength = _length(body[at]);
      if (at + idLength >= body.length) break;
      var id = 0;
      for (var i = 0; i < idLength; i++) {
        id = id << 8 | body[at + i];
      }
      at += idLength;
      if (at + _length(body[at]) > body.length) break;
      final (size, length) = _vint(body, at);
      at += length;
      if (at + size > body.length) break;
      out.add((id: id, data: Uint8List.sublistView(body, at, at += size)));
    }
    return out;
  }

  static int _uint(Uint8List data) => data.fold(0, (v, b) => v << 8 | b);

  static double _float(Uint8List data) => switch (data.length) {
    4 => ByteData.sublistView(data).getFloat32(0),
    8 => ByteData.sublistView(data).getFloat64(0),
    _ => 0,
  };
}
