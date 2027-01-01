import 'dart:typed_data';

/// Un son à convertir. [kind] est « aac », « ac-3 » ou « ec-3 »; [frames] est la
/// durée de chaque morceau de son, en échantillons.
typedef SoundKind = ({
  String kind,
  Uint8List setup,
  int rate,
  int channels,
  int frames,
});

/// Ramène un son AAC ou Dolby à de l'AAC à deux canaux. Sur l'iPhone, c'est
/// StereoSound.swift.
abstract interface class SoundMixer {
  /// Recommence à neuf. Faux si ce son ne peut pas être converti.
  Future<bool> open(SoundKind sound);

  /// Ce qui sort dure 1024 échantillons par morceau, avec [delay] de retard : les
  /// premiers appels en rendent un peu moins. Nul en cas d'échec.
  Future<List<Uint8List>?> mix(List<Uint8List> sounds);

  /// Le retard, en échantillons, de l'encodeur d'Apple.
  static const delay = 2112;
}
