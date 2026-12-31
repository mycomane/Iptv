import 'dart:typed_data';

/// Ramène un son AAC à plusieurs canaux à deux. Sur l'iPhone, c'est
/// StereoSound.swift.
abstract interface class SoundMixer {
  /// Recommence à neuf. Faux si ce son ne peut pas être converti.
  Future<bool> open(Uint8List setup, int rate, int channels);

  /// Un son de 1024 échantillons entre, un sort, avec [delay] de retard : les
  /// premiers appels en rendent un peu moins. Nul en cas d'échec.
  Future<List<Uint8List>?> mix(List<Uint8List> sounds);

  /// Le retard, en échantillons, de l'encodeur d'Apple.
  static const delay = 2112;
}
