enum CastState {
  /// La télé prépare l'image.
  waiting,
  playing,
  paused,

  /// La télé ne peut pas lire cette vidéo, ou ne répond pas.
  failed,

  /// Arrêté depuis la télé, ou télé perdue.
  ended,
}

/// Une télé à qui on donne l'adresse d'une vidéo.
abstract class CastTarget {
  CastTarget({required this.name});

  final String name;

  /// En attendant l'image, la télé montre une note de musique.
  bool get showsMusic => false;

  /// La même liste de morceaux, sans dire qu'elle ne fait que s'allonger.
  static const plainList = 'direct.m3u8';

  void Function(CastState state)? onState;

  /// Ce que la télé dit d'une erreur.
  String? detail;

  /// Pour les sous-classes.
  void tell(CastState state) => onState?.call(state);

  Future<void> load(Uri uri, String title);
  void play();
  void pause();
  Future<void> stop();
}
