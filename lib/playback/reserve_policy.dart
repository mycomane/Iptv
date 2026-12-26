import 'dart:math';

/// Règles de la réserve anti-gel du direct.
///
/// Un direct arrive à la vitesse où il est diffusé : une fois la lecture
/// partie, la réserve ne grossit pas d'elle-même. On lit donc un peu plus
/// lentement, sans changer la hauteur du son, jusqu'à la cible.
class ReservePolicy {
  const ReservePolicy({this.target = 60, this.start = 5, this.restart = 15});

  static const _mib = 1024 * 1024;
  static const _fillSpeed = 0.95;

  /// Marge sous la cible avant de ralentir de nouveau.
  static const _slack = 5;

  /// Réserve visée, en secondes.
  final int target;

  /// Réserve requise pour démarrer, en secondes.
  final int start;

  /// Réserve requise pour repartir après un gel : plus haute, sinon la même
  /// faiblesse du réseau en cause un autre aussitôt.
  final int restart;

  double nextSpeed({required double reserve, required double current}) {
    if (reserve >= target) return 1;
    if (reserve < target - _slack) return _fillSpeed;
    return current;
  }

  /// Réserve, en secondes, à refaire pendant un gel avant de repartir.
  int restartFor({
    required double receivedMbps,
    required double streamMbps,
    required int maxBytes,
  }) => restart;

  /// Plafond mémoire : 40 % de la mémoire libre, entre 48 et 300 Mio.
  /// [availableMemory] est nul quand l'appareil ne la donne pas (iPhone).
  static int maxBytes(int? availableMemory) => availableMemory == null
      ? 200 * _mib
      : min(300 * _mib, max(48 * _mib, availableMemory * 2 ~/ 5));

  Map<String, String> mpvOptions(int maxBytes) => {
    'cache': 'yes',
    // media_kit l'active : la réserve userait la mémoire flash de la télé.
    'cache-on-disk': 'no',
    'cache-secs': '${target + _slack}',
    'demuxer-readahead-secs': '${target + _slack}',
    'demuxer-max-bytes': '$maxBytes',
    // En direct, on ne recule pas : toute la mémoire va vers l'avant.
    'demuxer-max-back-bytes': '0',
    'cache-pause-initial': 'yes',
    'cache-pause-wait': '$start',
    // Le relais local peut rester muet pendant une coupure; c'est lui qui
    // gère les délais, pas mpv.
    'network-timeout': '0',
  };
}

/// Un fichier arrive aussi vite que la connexion le permet : on prend d'avance
/// tout ce que la mémoire accepte, sans toucher à la vitesse.
class FilePolicy extends ReservePolicy {
  const FilePolicy() : super(target: 1800, start: 3, restart: 10);

  /// Pour reculer de quelques secondes sans rien redemander.
  static const _behind = 24 * 1024 * 1024;

  @override
  double nextSpeed({required double reserve, required double current}) => 1;

  static const _slowRestart = 60;

  /// Connexion plus lente que la vidéo : un arrêt long vaut mieux que dix
  /// courts. La cible doit tenir dans la mémoire, sinon on n'en sortirait pas.
  @override
  int restartFor({
    required double receivedMbps,
    required double streamMbps,
    required int maxBytes,
  }) {
    if (receivedMbps <= 0 || receivedMbps >= streamMbps * 1.1) return restart;
    final fits = maxBytes * 8 / 1e6 / streamMbps * 0.6;
    return fits.clamp(restart, _slowRestart).round();
  }

  @override
  Map<String, String> mpvOptions(int maxBytes) => {
    ...super.mpvOptions(maxBytes),
    'demuxer-max-back-bytes': '$_behind',
  };
}
