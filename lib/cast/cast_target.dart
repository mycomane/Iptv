enum CastState {
  /// La télé prépare l'image.
  waiting,
  playing,
  paused,

  /// La télé ne peut pas lire cette vidéo, ou ne répond pas.
  failed,

  /// Arrêté depuis la télé, ou télé perdue.
  ended,

  /// Le film est rendu à la fin.
  finished,
}

/// Un film commence à [from], en secondes. [segmented] : une liste de morceaux,
/// sinon un seul fichier.
typedef FilmStart = ({double from, bool segmented});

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

  /// Sans [film], c'est une chaîne en direct.
  Future<void> load(Uri uri, String title, {FilmStart? film});

  /// Où en est la télé, en secondes.
  double get position => 0;

  /// Durée du film selon la télé; zéro tant qu'elle ne le sait pas.
  double get length => 0;
  void seek(double seconds) {}
  void play();
  void pause();
  Future<void> stop();
}
