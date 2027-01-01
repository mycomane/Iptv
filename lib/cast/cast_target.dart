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

/// Une télé à qui on donne l'adresse d'une vidéo.
abstract class CastTarget {
  CastTarget({required this.name, this.model = ''});

  final String name;

  /// Le modèle, quand la télé le dit : certaines ne lisent pas le 4K.
  final String model;

  /// En attendant l'image, la télé montre une note de musique.
  bool get showsMusic => false;

  /// Peut refuser un emballage et accepter l'autre.
  bool get changes => false;

  /// Ne lira jamais ce [format].
  bool refuses(String format) => false;

  /// Ne lit pas le son Dolby : il faut le convertir.
  bool get plainSound => false;

  /// A abandonné faute de recevoir la vidéo à temps.
  bool get late => false;

  /// La même liste de morceaux, sans dire qu'elle ne fait que s'allonger.
  static const plainList = 'direct.m3u8';

  /// Un film emballé comme une chaîne en direct.
  static const tsList = 'film-ts.m3u8';

  /// Un film HEVC dont on ne dit ni les couleurs ni le rythme.
  static const quietList = 'film-sobre.m3u8';

  void Function(CastState state)? onState;

  /// Ce que la télé dit d'une erreur.
  String? detail;

  /// Pour les sous-classes.
  void tell(CastState state) => onState?.call(state);

  /// Un film commence à [from], en secondes; sans lui, c'est une chaîne.
  Future<void> load(Uri uri, String title, {double? from});

  /// Où en est la télé, en secondes.
  double get position => 0;

  /// Durée du film selon la télé; zéro tant qu'elle ne le sait pas.
  double get length => 0;
  void seek(double seconds) {}
  void play();
  void pause();
  Future<void> stop();
}
