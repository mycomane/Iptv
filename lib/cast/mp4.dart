import 'dart:typed_data';

import 'mkv.dart';

/// Un fichier MP4, lu comme un MKV : les télés demandent un MP4 par plusieurs
/// bouts à la fois, ce qu'un abonnement à une connexion ne permet pas.
class Mp4File implements FilmFile {
  Mp4File._(this._file);

  final RemoteFile _file;
  @override
  final tracks = <MkvTrack>[];
  @override
  final cues = <MkvCue>[];
  @override
  double duration = 0;

  /// Toutes les images et tous les sons, dans l'ordre du fichier.
  final _samples = <_Sample>[];

  static const _maxIndex = 64 * 1024 * 1024;

  static bool recognizes(Uint8List head) =>
      head.length >= 8 && String.fromCharCodes(head, 4, 8) == 'ftyp';

  static Future<Mp4File> open(RemoteFile file) async {
    final mp4 = Mp4File._(file);
    var at = 0;
    while (true) {
      final head = await file.peek(at, 16);
      if (head.length < 8) throw const MkvException('MP4 sans index');
      final view = ByteData.sublistView(head);
      var size = view.getUint32(0);
      var skip = 8;
      if (size == 1 && head.length == 16) {
        size = view.getUint32(8) << 32 | view.getUint32(12);
        skip = 16;
      }
      if (String.fromCharCodes(head, 4, 8) == 'moov') {
        if (size > _maxIndex) throw const MkvException('MP4 illisible');
        mp4._read(await file.read(at + skip, size - skip));
        return mp4;
      }
      if (size < skip) throw const MkvException('MP4 sans index');
      at += size;
    }
  }

  void _read(Uint8List moov) {
    final scale = switch (_box(moov, 'mvhd')) {
      final b? when b[0] == 0 => ByteData.sublistView(b).getUint32(12),
      final b? => ByteData.sublistView(b).getUint32(20),
      null => 1000,
    };
    for (final (type, body) in _boxes(moov)) {
      if (type == 'trak') _readTrack(body, scale);
    }
    _samples.sort((a, b) => a.offset - b.offset);
    final video = tracks.where((t) => t.video).firstOrNull?.number;
    final keys = _samples.where((s) => s.track == video && s.key).toList()
      ..sort((a, b) => a.time.compareTo(b.time));
    for (final s in keys) {
      // Une image plus loin dans le film mais avant dans le fichier : rare, et
      // on ne pourrait pas s'y arrêter.
      if (cues.isEmpty || s.offset > cues.last.offset) {
        cues.add((time: s.time, offset: s.offset));
      }
    }
    if (cues.isEmpty) throw const MkvException('MP4 sans index');
  }

  void _readTrack(Uint8List trak, int movieScale) {
    final mdia = _box(trak, 'mdia');
    final mdhd = mdia == null ? null : _box(mdia, 'mdhd');
    final hdlr = mdia == null ? null : _box(mdia, 'hdlr');
    final minf = mdia == null ? null : _box(mdia, 'minf');
    final stbl = minf == null ? null : _box(minf, 'stbl');
    final stsd = stbl == null ? null : _box(stbl, 'stsd');
    if (mdhd == null || hdlr == null || stbl == null || stsd == null) return;
    final kind = String.fromCharCodes(hdlr, 8, 12);
    if (kind != 'vide' && kind != 'soun') return;
    final long = mdhd[0] == 1;
    final times = ByteData.sublistView(mdhd);
    final scale = times.getUint32(long ? 20 : 12);
    final code = times.getUint16(long ? 32 : 20);
    final track = MkvTrack()
      ..number = tracks.length + 1
      ..type = kind == 'vide' ? 1 : 2
      ..language = String.fromCharCodes([
        for (final shift in [10, 5, 0]) 0x60 + (code >> shift & 0x1F),
      ]);
    final (entry, body) = _boxes(Uint8List.sublistView(stsd, 8)).first;
    final fields = ByteData.sublistView(body);
    if (track.video) {
      track
        ..width = fields.getUint16(24)
        ..height = fields.getUint16(26);
      final inside = Uint8List.sublistView(body, 78);
      track.codec = switch (entry) {
        'avc1' || 'avc3' => 'V_MPEG4/ISO/AVC',
        'hvc1' || 'hev1' => 'V_MPEGH/ISO/HEVC',
        _ => entry,
      };
      track.private =
          _box(inside, 'avcC') ?? _box(inside, 'hvcC') ?? Uint8List(0);
      final colr = _box(inside, 'colr');
      if (colr != null &&
          colr.length >= 11 &&
          String.fromCharCodes(colr, 0, 4) == 'nclx') {
        track
          ..colors = [
            for (final i in [5, 7, 9]) colr[i],
          ]
          ..fullRange = colr[10] & 0x80 != 0;
      }
    } else {
      track
        ..channels = fields.getUint16(16)
        ..rate = fields.getUint16(24).toDouble();
      final setup = entry != 'mp4a'
          ? null
          : _setup(
              _box(
                Uint8List.sublistView(body, fields.getUint16(8) == 1 ? 44 : 28),
                'esds',
              ),
            );
      if (setup != null) track.private = setup;
      track.codec = switch (entry) {
        'ac-3' => 'A_AC3',
        'ec-3' => 'A_EAC3',
        'mp4a' when setup != null => 'A_AAC',
        _ => entry,
      };
    }
    tracks.add(track);
    final delay = _delay(trak, movieScale, scale);
    final end = _readSamples(stbl, track, scale, delay);
    if (end > duration) duration = end;
  }

  /// De combien la piste est décalée, en secondes.
  static double _delay(Uint8List trak, int movieScale, int scale) {
    final edits = _box(trak, 'edts');
    final list = edits == null ? null : _box(edits, 'elst');
    if (list == null) return 0;
    final view = ByteData.sublistView(list);
    final long = list[0] == 1;
    var wait = 0.0;
    for (var i = 0, at = 8; i < view.getUint32(4); i++) {
      final length = long ? view.getUint64(at) : view.getUint32(at);
      final from = long ? view.getInt64(at + 8) : view.getInt32(at + 4);
      if (from >= 0) return wait - from / scale;
      wait += length / movieScale;
      at += long ? 20 : 12;
    }
    return wait;
  }

  /// Rend la fin de la piste, en secondes.
  double _readSamples(Uint8List stbl, MkvTrack track, int scale, double delay) {
    ByteData? table(String name) => switch (_box(stbl, name)) {
      final b? => ByteData.sublistView(b),
      null => null,
    };
    final (sizes, chunks, lengths) = (
      table('stsz'),
      table('stsc'),
      table('stts'),
    );
    final near = table('stco');
    final offsets = near ?? table('co64');
    if (sizes == null || chunks == null || lengths == null || offsets == null) {
      throw const MkvException('MP4 illisible');
    }
    final count = sizes.getUint32(8);
    final same = sizes.getUint32(4);
    final keys = switch (table('stss')) {
      final t? => {
        for (var i = 0; i < t.getUint32(4); i++) t.getUint32(8 + i * 4) - 1,
      },
      null => null,
    };
    final shifts = table('ctts');
    var (shiftRow, shiftLeft) = (-1, 0);
    var (lengthRow, lengthLeft) = (-1, 0);
    var (time, sample, chunkRow) = (0, 0, 0);
    for (var c = 0; c < offsets.getUint32(4) && sample < count; c++) {
      while (chunkRow + 1 < chunks.getUint32(4) &&
          chunks.getUint32(8 + (chunkRow + 1) * 12) <= c + 1) {
        chunkRow++;
      }
      var at = near != null
          ? offsets.getUint32(8 + c * 4)
          : offsets.getUint64(8 + c * 8);
      final inside = chunks.getUint32(12 + chunkRow * 12);
      for (var i = 0; i < inside && sample < count; i++, sample++) {
        while (lengthLeft == 0 && lengthRow + 1 < lengths.getUint32(4)) {
          lengthLeft = lengths.getUint32(8 + ++lengthRow * 8);
        }
        var shift = 0;
        if (shifts != null) {
          while (shiftLeft == 0 && shiftRow + 1 < shifts.getUint32(4)) {
            shiftLeft = shifts.getUint32(8 + ++shiftRow * 8);
          }
          if (shiftRow >= 0) shift = shifts.getInt32(12 + shiftRow * 8);
          shiftLeft--;
        }
        final size = same > 0 ? same : sizes.getUint32(12 + sample * 4);
        _samples.add(
          _Sample(
            track.number,
            at,
            size,
            (time + shift) / scale + delay,
            keys?.contains(sample) ?? true,
          ),
        );
        at += size;
        time += lengths.getUint32(12 + lengthRow * 8);
        lengthLeft--;
      }
    }
    return time / scale + delay;
  }

  @override
  Stream<MkvBlock> blocks([int? offset]) async* {
    var low = 0;
    var high = _samples.length;
    while (offset != null && low < high) {
      final middle = (low + high) ~/ 2;
      _samples[middle].offset < offset ? low = middle + 1 : high = middle;
    }
    for (final s in _samples.skip(low)) {
      final data = await _file.read(s.offset, s.size);
      if (data.length < s.size) return;
      yield (track: s.track, time: s.time, key: s.key, frames: [data]);
    }
  }

  /// Le réglage du son AAC, au fond de ses boîtes. Nul pour un autre son.
  static Uint8List? _setup(Uint8List? esds) {
    if (esds == null) return null;
    var at = 4;
    while (at + 2 < esds.length) {
      final tag = esds[at++];
      var size = 0;
      int byte;
      do {
        byte = esds[at++];
        size = size << 7 | byte & 0x7F;
      } while (byte & 0x80 != 0 && at < esds.length);
      switch (tag) {
        case 3:
          at += 3;
        case 4:
          if (esds[at] != 0x40) return null;
          at += 13;
        case 5 when at + size <= esds.length:
          return Uint8List.sublistView(esds, at, at + size);
        default:
          at += size;
      }
    }
    return null;
  }

  static Uint8List? _box(Uint8List body, String type) =>
      _boxes(body).where((b) => b.$1 == type).firstOrNull?.$2;

  static Iterable<(String, Uint8List)> _boxes(Uint8List body) sync* {
    final view = ByteData.sublistView(body);
    for (var at = 0; at + 8 <= body.length;) {
      final size = view.getUint32(at);
      if (size < 8 || at + size > body.length) return;
      yield (
        String.fromCharCodes(body, at + 4, at + 8),
        Uint8List.sublistView(body, at + 8, at + size),
      );
      at += size;
    }
  }
}

class _Sample {
  const _Sample(this.track, this.offset, this.size, this.time, this.key);

  final int track;
  final int offset;
  final int size;
  final double time;
  final bool key;
}
