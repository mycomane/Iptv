import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'hevc.dart';
import 'mkv.dart';
import 'sound_mixer.dart';

/// Une image ou un son prêt pour la télé. Les temps sont dans l'unité de la
/// piste.
typedef Sample = ({Uint8List data, int duration, int shift, bool key});

/// Une piste emballée en MP4, sans rien recompresser.
class Mp4Track {
  Mp4Track._(
    this.source,
    this.id,
    this.timescale,
    this.codec,
    this._entry, {
    this.frameLength = 0,
  });

  final MkvTrack source;
  final int id;
  final int timescale;

  /// Tel que HLS le nomme.
  final String codec;
  final Uint8List _entry;

  /// Échantillons par son; zéro pour l'image.
  final int frameLength;

  /// Nul si aucune télé ne lit ce format.
  static Mp4Track? video(MkvTrack t) {
    if (t.packed || t.private.length < 13) return null;
    final (box, config, codec) = switch (t.codec) {
      'V_MPEG4/ISO/AVC' => (
        'avc1',
        'avcC',
        'avc1.${[t.private[1], t.private[2], t.private[3]].map(_hex).join()}',
      ),
      'V_MPEGH/ISO/HEVC' => ('hvc1', 'hvcC', _hevc(t.private)),
      _ => ('', '', ''),
    };
    if (box == '') return null;
    // L'image a raison sur l'en-tête du fichier.
    if (box == 'hvc1') {
      if (hevcColors(t.private) case (final colors, final full)) {
        t
          ..colors = colors
          ..fullRange = full;
      }
    }
    final entry = _box(box, [
      ...List.filled(6, 0), 0, 1, //
      ...List.filled(16, 0),
      ..._u16(t.width), ..._u16(t.height),
      0, 0x48, 0, 0, 0, 0x48, 0, 0, 0, 0, 0, 0, 0, 1,
      ...List.filled(32, 0), 0, 0x18, 0xFF, 0xFF,
      ..._box(config, t.private),
      // Sans ça, une télé peut montrer un film HDR délavé, ou le refuser.
      if (t.colors.any((c) => c != 2))
        ..._box('colr', [
          ...ascii.encode('nclx'),
          for (final c in t.colors) ..._u16(c),
          t.fullRange ? 0x80 : 0,
        ]),
    ]);
    return Mp4Track._(t, 1, 90000, codec, entry);
  }

  /// Vrai si [audio] saura l'emballer.
  static bool plays(MkvTrack t) =>
      !t.packed &&
      (t.codec.startsWith('A_AAC') ||
          t.codec == 'A_AC3' ||
          t.codec == 'A_EAC3');

  /// [first] est le premier son de la piste.
  static Mp4Track? audio(MkvTrack t, Uint8List first) {
    var rate = t.rate.round();
    var length = 1024;
    String box, codec;
    List<int> config;
    if (t.codec.startsWith('A_AAC')) {
      final setup = t.private.length >= 2 ? t.private : _aac(rate, t.channels);
      final index = (setup[0] & 7) << 1 | setup[1] >> 7;
      if (index < _rates.length) rate = _rates[index];
      box = 'mp4a';
      codec = 'mp4a.40.${setup[0] >> 3}';
      config = _esds(setup);
    } else if (first.length < 8 || first[0] != 0x0B || first[1] != 0x77) {
      return null;
    } else if (t.codec == 'A_AC3') {
      length = 1536;
      final bits = _Bits(first, 32);
      final fscod = bits.take(2), size = bits.take(6);
      final bsid = bits.take(5), bsmod = bits.take(3), acmod = bits.take(3);
      if (acmod & 1 != 0 && acmod != 1) bits.take(2);
      if (acmod & 4 != 0) bits.take(2);
      if (acmod == 2) bits.take(2);
      final lfe = bits.take(1);
      final all =
          fscod << 22 |
          bsid << 17 |
          bsmod << 14 |
          acmod << 11 |
          lfe << 10 |
          size >> 1 << 5;
      box = 'ac-3';
      codec = 'ac-3';
      config = _box('dac3', [all >> 16, all >> 8 & 0xFF, all & 0xFF]);
    } else if (t.codec == 'A_EAC3') {
      final bits = _Bits(first, 21);
      final size = (bits.take(11) + 1) * 2;
      final fscod = bits.take(2), blocks = bits.take(2);
      final acmod = bits.take(3), lfe = bits.take(1), bsid = bits.take(5);
      length = fscod == 3 ? 1536 : const [256, 512, 768, 1536][blocks];
      final kbps = size * 8 * rate ~/ length ~/ 1000;
      box = 'ec-3';
      codec = 'ec-3';
      config = _box('dec3', [
        kbps >> 5 & 0xFF, kbps << 3 & 0xFF, //
        fscod << 6 | bsid << 1, acmod << 1 | lfe, 0,
      ]);
    } else {
      return null;
    }
    if (rate <= 0) return null;
    final entry = _box(box, [
      ...List.filled(6, 0), 0, 1, ...List.filled(8, 0), //
      ..._u16(t.channels), 0, 16, 0, 0, 0, 0, ..._u16(rate), 0, 0,
      ...config,
    ]);
    return Mp4Track._(t, 2, rate, codec, entry, frameLength: length);
  }

  /// Une piste AAC à deux canaux, à la place de [t].
  static MkvTrack stereo(MkvTrack t, int rate) => MkvTrack()
    ..number = t.number
    ..type = t.type
    ..codec = 'A_AAC'
    ..language = t.language
    ..rate = rate.toDouble()
    ..channels = 2;

  /// Ce qu'il faut pour convertir un son Dolby en stéréo; [first] est le premier
  /// de la piste. Nul si ce n'en est pas, ou s'il est trop inhabituel.
  static SoundKind? dolby(MkvTrack t, Uint8List first) {
    final track = t.codec.startsWith('A_AAC') ? null : audio(t, first);
    if (track == null) return null;
    final int acmod, lfe;
    if (t.codec == 'A_AC3') {
      final bits = _Bits(first, 48);
      acmod = bits.take(3);
      if (acmod & 1 != 0 && acmod != 1) bits.take(2);
      if (acmod & 4 != 0) bits.take(2);
      if (acmod == 2) bits.take(2);
      lfe = bits.take(1);
    } else {
      final bits = _Bits(first, 36);
      acmod = bits.take(3);
      lfe = bits.take(1);
    }
    final channels = switch ((acmod, lfe)) {
      (1, 0) => 1,
      (2, 0) => 2,
      (7, _) => 5 + lfe,
      _ => 0,
    };
    if (channels == 0) return null;
    return (
      kind: track.codec,
      setup: Uint8List(0),
      rate: track.timescale,
      channels: channels,
      frames: track.frameLength,
    );
  }

  /// Ce qu'il faut pour convertir un son AAC en stéréo. Nul si c'est inutile ou
  /// si ce n'est pas de l'AAC ordinaire.
  static SoundKind? folded(MkvTrack t) {
    if (!t.codec.startsWith('A_AAC')) return null;
    final setup = t.private.length >= 2
        ? t.private
        : Uint8List.fromList(_aac(t.rate.round(), t.channels));
    final index = (setup[0] & 7) << 1 | setup[1] >> 7;
    final code = setup[1] >> 3 & 15;
    if (setup[0] >> 3 != 2 || index >= _rates.length) return null;
    if (code < 3 || code > 7) return null;
    final rate = _rates[index];
    return (
      kind: 'aac',
      // Sans l'en-tête de la boîte ni sa version.
      setup: Uint8List.fromList(_esds(setup).sublist(12)),
      rate: rate,
      channels: code == 7 ? 8 : code,
      frames: 1024,
    );
  }

  /// Les réglages d'un son AAC.
  Uint8List get setup => source.private.length >= 2
      ? source.private
      : Uint8List.fromList(_aac(timescale, source.channels));

  static const _rates = [
    96000, 88200, 64000, 48000, 44100, 32000, 24000, 22050, 16000, 12000, //
    11025, 8000, 7350,
  ];

  static List<int> _aac(int rate, int channels) {
    final index = max(0, _rates.indexOf(rate));
    return [2 << 3 | index >> 1, (index & 1) << 7 | channels << 3];
  }

  static List<int> _esds(List<int> setup) {
    List<int> part(int tag, List<int> body) => [tag, body.length, ...body];
    return _box('esds', [
      0, 0, 0, 0, //
      ...part(3, [
        0,
        0,
        0,
        ...part(4, [0x40, 0x15, ...List.filled(11, 0), ...part(5, setup)]),
        ...part(6, [2]),
      ]),
    ]);
  }

  static String _hevc(Uint8List c) {
    final space = const ['', 'A', 'B', 'C'][c[1] >> 6];
    final flags = ByteData.sublistView(c).getUint32(2);
    var reversed = 0;
    for (var i = 0; i < 32; i++) {
      reversed = reversed << 1 | flags >> i & 1;
    }
    final limits = c.sublist(6, 12).toList();
    while (limits.isNotEmpty && limits.last == 0) {
      limits.removeLast();
    }
    return [
      'hvc1',
      '$space${c[1] & 0x1F}',
      reversed.toRadixString(16).toUpperCase(),
      '${c[1] & 0x20 != 0 ? 'H' : 'L'}${c[12]}',
      for (final b in limits) b.toRadixString(16).toUpperCase(),
    ].join('.');
  }

  static String _hex(int byte) => byte.toRadixString(16).padLeft(2, '0');

  Uint8List _trak() {
    final sound = frameLength > 0;
    final matrix = [
      0, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1, 0, 0, //
      0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0x40, 0, 0, 0,
    ];
    return _box('trak', [
      ..._box('tkhd', [
        0, 0, 0, 7, ...List.filled(8, 0), ..._u32(id), ...List.filled(16, 0),
        0, 0, 0, 0, sound ? 1 : 0, 0, 0, 0, ...matrix, //
        ..._u16(source.width), 0, 0, ..._u16(source.height), 0, 0,
      ]),
      ..._box('mdia', [
        ..._box('mdhd', [
          ...List.filled(12, 0), ..._u32(timescale), 0, 0, 0, 0, 0x55, 0xC4, //
          0, 0,
        ]),
        ..._box('hdlr', [
          ...List.filled(8, 0), ...ascii.encode(sound ? 'soun' : 'vide'), //
          ...List.filled(13, 0),
        ]),
        ..._box('minf', [
          ...sound
              ? _box('smhd', List.filled(8, 0))
              : _box('vmhd', [0, 0, 0, 1, ...List.filled(8, 0)]),
          ..._box('dinf', [
            ..._box('dref', [
              0, 0, 0, 0, 0, 0, 0, 1, //
              ..._box('url ', [0, 0, 0, 1]),
            ]),
          ]),
          ..._box('stbl', [
            ..._box('stsd', [0, 0, 0, 0, 0, 0, 0, 1, ..._entry]),
            ..._box('stts', List.filled(8, 0)),
            ..._box('stsc', List.filled(8, 0)),
            ..._box('stsz', List.filled(12, 0)),
            ..._box('stco', List.filled(8, 0)),
          ]),
        ]),
      ]),
    ]);
  }

  /// L'en-tête commun à tous les morceaux.
  static Uint8List header(List<Mp4Track> tracks) => Uint8List.fromList([
    ..._box('ftyp', [
      ...ascii.encode('iso6'), 0, 0, 0, 1, ...ascii.encode('iso6cmfcmp41'), //
    ]),
    ..._box('moov', [
      ..._box('mvhd', [
        ...List.filled(12, 0), ..._u32(1000), 0, 0, 0, 0, 0, 1, 0, 0, 1, 0, //
        ...List.filled(10, 0),
        0, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1, 0, 0,
        0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0x40, 0, 0, 0,
        ...List.filled(24, 0), ..._u32(3),
      ]),
      for (final t in tracks) ...t._trak(),
      ..._box('mvex', [
        for (final t in tracks)
          ..._box('trex', [
            0, 0, 0, 0, ..._u32(t.id), ..._u32(1), ...List.filled(12, 0), //
          ]),
      ]),
    ]),
  ]);

  /// Un morceau : pour chaque piste, son départ et son contenu.
  static Uint8List fragment(
    int number,
    List<(Mp4Track, int, List<Sample>)> parts,
  ) {
    final filled = parts.where((p) => p.$3.isNotEmpty).toList();
    // Taille fixée d'avance : les adresses en dépendent.
    var head = 8 + 16;
    for (final (_, _, samples) in filled) {
      head += 8 + 16 + 20 + 20 + 16 * samples.length;
    }
    final out = BytesBuilder(copy: false);
    final moof = BytesBuilder();
    var offset = head + 8;
    var total = 8;
    for (final (track, start, samples) in filled) {
      final table = ByteData(16 * samples.length);
      var size = 0;
      for (final (i, s) in samples.indexed) {
        table
          ..setUint32(i * 16, s.duration)
          ..setUint32(i * 16 + 4, s.data.length)
          ..setUint32(i * 16 + 8, s.key ? 0x02000000 : 0x01010000)
          ..setInt32(i * 16 + 12, s.shift);
        size += s.data.length;
      }
      moof.add(
        _box('traf', [
          ..._box('tfhd', [0, 2, 0, 0, ..._u32(track.id)]),
          ..._box('tfdt', [1, 0, 0, 0, ..._u32(start >> 32), ..._u32(start)]),
          ..._box('trun', [
            1, 0, 0x0F, 1, ..._u32(samples.length), ..._u32(offset), //
            ...table.buffer.asUint8List(),
          ]),
        ]),
      );
      offset += size;
      total += size;
    }
    out
      ..add(
        _box('moof', [
          ..._box('mfhd', [0, 0, 0, 0, ..._u32(number + 1)]),
          ...moof.takeBytes(),
        ]),
      )
      ..add([..._u32(total), ...ascii.encode('mdat')]);
    for (final (_, _, samples) in filled) {
      for (final s in samples) {
        out.add(s.data);
      }
    }
    return out.takeBytes();
  }

  static List<int> _u16(int v) => [v >> 8 & 0xFF, v & 0xFF];
  static List<int> _u32(int v) => [
    v >> 24 & 0xFF,
    v >> 16 & 0xFF,
    v >> 8 & 0xFF,
    v & 0xFF,
  ];

  static Uint8List _box(String type, List<int> body) =>
      Uint8List(body.length + 8)
        ..setAll(0, _u32(body.length + 8))
        ..setAll(4, ascii.encode(type))
        ..setAll(8, body);
}

class _Bits {
  _Bits(this._data, this._at);

  final Uint8List _data;
  int _at;

  int take(int count) {
    var value = 0;
    for (var i = 0; i < count; i++, _at++) {
      final byte = _at >> 3 < _data.length ? _data[_at >> 3] : 0;
      value = value << 1 | byte >> (7 - _at % 8) & 1;
    }
    return value;
  }
}
