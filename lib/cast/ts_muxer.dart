import 'dart:math';
import 'dart:typed_data';

import 'fmp4.dart';

/// Emballe un morceau de film en MPEG-TS, comme les chaînes en direct : certains
/// Chromecast ne lisent que ça. Seulement pour une image H.264.
class TsMuxer {
  TsMuxer(this._video, this._sound);

  final Mp4Track _video;
  final Mp4Track? _sound;

  static bool takes(Mp4Track video) => video.source.codec == 'V_MPEG4/ISO/AVC';

  static const _clock = 90000;

  /// Les temps commencent un peu après zéro, comme partout : une image se décode
  /// avant d'être montrée.
  static const _base = 126000;

  /// Assez d'avance pour les images les plus en désordre.
  static const _early = 36000;

  /// Plusieurs sons par envoi : moins d'emballage.
  static const _together = 6;

  final _out = BytesBuilder();
  final _counters = <int, int>{};

  /// Les mêmes morceaux que [Mp4Track.fragment].
  Uint8List segment(List<(Mp4Track, int, List<Sample>)> parts) {
    _counters.clear();
    // Le compte des paquets de chaque piste revient à zéro à la fin de chaque
    // morceau : la télé peut les prendre dans n'importe quel ordre.
    for (var i = 0; i < 16; i++) {
      _table(0, _pat);
      _table(_pmtPid, _pmt);
    }
    final pieces =
        <({int pid, int stream, int pts, int dts, Uint8List data, bool key})>[];
    for (final (track, start, samples) in parts) {
      var at = start;
      if (identical(track, _video)) {
        for (final s in samples) {
          final pts = _time(at + s.shift, track);
          pieces.add((
            pid: _videoPid,
            stream: 0xE0,
            pts: pts,
            dts: min(pts, _time(at, track) - _early),
            data: _picture(s),
            key: s.key,
          ));
          at += s.duration;
        }
      } else {
        for (var i = 0; i < samples.length; i += _together) {
          final group = samples.skip(i).take(_together);
          final pts = _time(at, track);
          final data = BytesBuilder(copy: false);
          for (final s in group) {
            if (_aac case final setup?) data.add(_adts(setup, s.data.length));
            data.add(s.data);
            at += s.duration;
          }
          pieces.add((
            pid: _soundPid,
            stream: _aac == null ? 0xBD : 0xC0,
            pts: pts,
            dts: pts,
            data: data.takeBytes(),
            key: true,
          ));
        }
      }
    }
    // Image et son mêlés, dans l'ordre où il les faut.
    final order = [for (var i = 0; i < pieces.length; i++) i]
      ..sort((a, b) {
        final by = pieces[a].dts - pieces[b].dts;
        return by != 0 ? by : a - b;
      });
    final last = {for (final i in order) pieces[i].pid: i};
    for (final i in order) {
      final p = pieces[i];
      _packets(
        p.pid,
        _wrapped(p.stream, p.pts, p.dts, p.data),
        clock: p.pid == _videoPid ? p.dts : null,
        key: p.key,
        close: last[p.pid] == i,
      );
    }
    return _out.takeBytes();
  }

  int _time(int at, Mp4Track track) =>
      _base + (at * _clock / track.timescale).round();

  static const _pmtPid = 0x1000;
  static const _videoPid = 0x100;
  static const _soundPid = 0x101;

  late final Uint8List? _aac = switch (_sound) {
    final s? when s.source.codec.startsWith('A_AAC') => s.setup,
    _ => null,
  };

  static final _pat = _section(0, 1, [0, 1, 0xE0 | _pmtPid >> 8, 0]);

  late final _pmt = _section(2, 1, [
    0xE0 | _videoPid >> 8, _videoPid & 0xFF, 0xF0, 0, //
    0x1B, 0xE0 | _videoPid >> 8, _videoPid & 0xFF, 0xF0, 0,
    if (_sound != null) ...[
      switch (_sound.source.codec) {
        'A_AC3' => 0x81,
        'A_EAC3' => 0x87,
        _ => 0x0F,
      },
      0xE0 | _soundPid >> 8, _soundPid & 0xFF, 0xF0, 0, //
    ],
  ]);

  static Uint8List _section(int table, int id, List<int> body) {
    final size = body.length + 9;
    final bytes = [
      table, 0xB0 | size >> 8, size & 0xFF, id >> 8, id & 0xFF, 0xC1, 0, 0, //
      ...body,
    ];
    var crc = 0xFFFFFFFF;
    for (final byte in bytes) {
      crc ^= byte << 24;
      for (var i = 0; i < 8; i++) {
        crc =
            (crc << 1 ^ (crc & 0x80000000 != 0 ? 0x04C11DB7 : 0)) & 0xFFFFFFFF;
      }
    }
    return Uint8List.fromList([
      ...bytes,
      for (final shift in [24, 16, 8, 0]) crc >> shift & 0xFF,
    ]);
  }

  int _count(int pid) {
    final now = _counters[pid] ?? 0;
    _counters[pid] = (now + 1) & 15;
    return now;
  }

  void _table(int pid, Uint8List section) {
    final packet = Uint8List(188)..fillRange(0, 188, 0xFF);
    packet
      ..setAll(0, [0x47, 0x40 | pid >> 8, pid & 0xFF, 0x10 | _count(pid), 0])
      ..setAll(5, section);
    _out.add(packet);
  }

  /// Les réglages de l'image, à répéter devant chaque image complète.
  late final Uint8List _settings = () {
    final config = _video.source.private;
    final out = BytesBuilder();
    var at = 5;
    for (var pass = 0; pass < 2; pass++) {
      final count = config[at++] & (pass == 0 ? 0x1F : 0xFF);
      for (var i = 0; i < count; i++) {
        final size = config[at] << 8 | config[at + 1];
        out
          ..add(const [0, 0, 0, 1])
          ..add(Uint8List.sublistView(config, at + 2, at + 2 + size));
        at += 2 + size;
      }
    }
    return out.takeBytes();
  }();

  /// Un MP4 donne la taille de chaque partie d'image; un TS les sépare par une
  /// marque.
  Uint8List _picture(Sample s) {
    final sizes = (_video.source.private[4] & 3) + 1;
    final out = BytesBuilder()..add(const [0, 0, 0, 1, 9, 0xF0]);
    if (s.key) out.add(_settings);
    final data = s.data;
    for (var at = 0; at + sizes <= data.length;) {
      var size = 0;
      for (var i = 0; i < sizes; i++) {
        size = size << 8 | data[at + i];
      }
      at += sizes;
      if (size == 0) continue;
      final end = min(at + size, data.length);
      // 9 : la marque de début d'image, déjà mise.
      if (data[at] & 0x1F != 9) {
        out
          ..add(const [0, 0, 1])
          ..add(Uint8List.sublistView(data, at, end));
      }
      at = end;
    }
    return out.takeBytes();
  }

  static Uint8List _adts(Uint8List setup, int length) {
    final kind = setup[0] >> 3;
    final rate = (setup[0] & 7) << 1 | setup[1] >> 7;
    final channels = setup[1] >> 3 & 15;
    final all = length + 7;
    return Uint8List.fromList([
      0xFF, 0xF1, //
      // Un son « HE » s'annonce comme de l'AAC ordinaire.
      (kind > 4 ? 1 : kind - 1) << 6 | rate << 2 | channels >> 2,
      (channels & 3) << 6 | all >> 11,
      all >> 3 & 0xFF,
      (all & 7) << 5 | 0x1F,
      0xFC,
    ]);
  }

  static Uint8List _wrapped(int stream, int pts, int dts, Uint8List data) {
    List<int> time(int mark, int t) => [
      mark << 4 | (t >> 30 & 7) << 1 | 1,
      t >> 22 & 0xFF,
      (t >> 15 & 0x7F) << 1 | 1,
      t >> 7 & 0xFF,
      (t & 0x7F) << 1 | 1,
    ];
    final times = pts == dts
        ? time(2, pts)
        : [...time(3, pts), ...time(1, dts)];
    // La taille d'une image peut dépasser le champ : zéro veut dire « jusqu'à la
    // suivante ».
    final size = data.length + 3 + times.length;
    final small = stream != 0xE0 && size < 65536 ? size : 0;
    final head = [
      0, 0, 1, stream, small >> 8, small & 0xFF, //
      0x84, pts == dts ? 0x80 : 0xC0, times.length, ...times,
    ];
    return Uint8List(head.length + data.length)
      ..setAll(0, head)
      ..setAll(head.length, data);
  }

  void _packets(
    int pid,
    Uint8List data, {
    int? clock,
    required bool key,
    required bool close,
  }) {
    // Ce que l'heure prend dans le premier paquet.
    final extra = clock == null ? 2 : 8;
    var left = ((data.length + extra) / 184).ceil();
    if (close) left += (16 - ((_counters[pid] ?? 0) + left) % 16) % 16;
    var at = 0;
    for (var first = true; at < data.length || left > 0; first = false) {
      final room = first ? 184 - extra : 184;
      // Réparti sur les paquets qui restent quand on en ajoute à la fin.
      final take = min(
        min(room, data.length - at),
        close && left > 0 ? ((data.length - at) / left).ceil() : room,
      );
      final packet = Uint8List(188);
      final field = 184 - take;
      packet.setAll(0, [
        0x47,
        (first ? 0x40 : 0) | pid >> 8,
        pid & 0xFF,
        (field > 0 ? 0x20 : 0) | (take > 0 ? 0x10 : 0) | _count(pid),
      ]);
      if (field > 0) {
        packet[4] = field - 1;
        if (field > 1) {
          packet[5] = first ? (key ? 0x40 : 0) | (clock == null ? 0 : 0x10) : 0;
          var fill = 6;
          if (first && clock != null) {
            packet.setAll(6, [
              clock >> 25 & 0xFF, clock >> 17 & 0xFF, clock >> 9 & 0xFF, //
              clock >> 1 & 0xFF, (clock & 1) << 7 | 0x7E, 0,
            ]);
            fill = 12;
          }
          packet.fillRange(fill, 4 + field, 0xFF);
        }
      }
      packet.setRange(188 - take, 188, data, at);
      _out.add(packet);
      at += take;
      left--;
    }
  }
}
