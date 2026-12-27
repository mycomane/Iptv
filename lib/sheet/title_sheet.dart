import '../trends/trend.dart';
import '../vod/models.dart';
import '../xtream/models.dart';

/// Une image de TMDB, à la largeur voulue.
class SheetImage {
  const SheetImage(this.path);

  static SheetImage? parse(Object? path) {
    final text = asText(path);
    return text != null && _valid.hasMatch(text) ? SheetImage(text) : null;
  }

  static final _valid = RegExp(r'^/\w+\.(jpg|png)$');

  /// Remplacé par le faux serveur dans les démonstrations.
  static String host = 'https://image.tmdb.org/t/p';

  final String path;

  /// [size] : une des largeurs que TMDB offre, comme « w780 ».
  String url(String size) => '$host/$size$path';
}

typedef CastMember = ({String name, String? role, SheetImage? photo});

/// La fiche d'un film ou d'une série selon TMDB.
class TitleSheet {
  const TitleSheet({
    required this.id,
    required this.name,
    this.plot,
    this.score,
    this.certificate,
    this.released,
    this.duration,
    this.genres = const [],
    this.directors = const [],
    this.countries = const [],
    this.cast = const [],
    this.logo,
    this.poster,
    this.backdrop,
    this.pictures = const [],
    this.similar = const [],
  });

  static const _maxCast = 20;
  static const _maxPictures = 12;

  /// En dessous, une note ne veut rien dire.
  static const _minVotes = 10;

  static TitleSheet? fromTmdb(TitleKind kind, Object? json) {
    final root = asMap(json);
    final trend = Trend.fromTmdb(root);
    if (trend == null) return null;
    final movie = kind == TitleKind.movie;
    final credits = asMap(root['credits']);
    final images = asMap(root['images']);
    final backdrops = _maps(images['backdrops']).toList();
    // Sans texte dessus : le titre est déjà écrit par-dessus.
    SheetImage? plain(Iterable<Map<String, dynamic>> images) => images
        .where((i) => i['iso_639_1'] == null)
        .map((i) => SheetImage.parse(i['file_path']))
        .nonNulls
        .firstOrNull;
    final votes = asInt(root['vote_count']) ?? 0;
    final score = root['vote_average'];
    final minutes = asInt(root['runtime']) ?? 0;
    final people = movie
        ? _maps(credits['crew']).where((p) => p['job'] == 'Director')
        : _maps(root['created_by']);
    return TitleSheet(
      id: trend.id,
      name: trend.name,
      plot: _plot(root),
      score: score is num && votes >= _minVotes ? (score * 10).round() : null,
      certificate: movie ? _movieCertificate(root) : _seriesCertificate(root),
      released: trend.released,
      duration: minutes > 0 ? Duration(minutes: minutes) : null,
      genres: _names(_maps(root['genres'])),
      directors: _names(people),
      countries: [
        for (final code
            in root['origin_country'] is List
                ? root['origin_country'] as List
                : const <Object?>[])
          ?_countries[code],
      ],
      cast: [
        for (final p in _maps(credits['cast']).take(_maxCast))
          if (asText(p['name']) case final name?)
            (
              name: name,
              role: asText(p['character']),
              photo: SheetImage.parse(p['profile_path']),
            ),
      ],
      logo: _logo(_maps(images['logos'])),
      poster: plain(_maps(images['posters'])),
      backdrop: plain(backdrops) ?? SheetImage.parse(root['backdrop_path']),
      pictures: [
        ...backdrops
            .map((i) => SheetImage.parse(i['file_path']))
            .nonNulls
            .take(_maxPictures),
      ],
      similar: [
        for (final list in ['recommendations', 'similar'])
          for (final item in _maps(asMap(root[list])['results']))
            ?Trend.fromTmdb(item),
      ],
    );
  }

  final int id;
  final String name;
  final String? plot;

  /// Note du public, sur 100.
  final int? score;

  /// « 13+ », « PG », « TV-MA ».
  final String? certificate;
  final DateTime? released;
  final Duration? duration;
  final List<String> genres;

  /// Réalisation d'un film, création d'une série.
  final List<String> directors;
  final List<String> countries;
  final List<CastMember> cast;
  final SheetImage? logo;

  /// Affiche sans texte.
  final SheetImage? poster;
  final SheetImage? backdrop;
  final List<SheetImage> pictures;

  /// À croiser avec ce que le fournisseur offre.
  final List<Trend> similar;

  /// Québec, France, puis anglais : TMDB laisse vide ce qui n'est pas traduit.
  static String? _plot(Map<String, dynamic> root) {
    final own = asText(root['overview']);
    if (own != null) return own;
    final translations = _maps(asMap(root['translations'])['translations'])
        .toList();
    for (final (language, country) in const [
      ('fr', 'CA'),
      ('fr', null),
      ('en', null),
    ]) {
      for (final t in translations) {
        if (t['iso_639_1'] != language ||
            country != null && t['iso_3166_1'] != country) {
          continue;
        }
        if (asText(asMap(t['data'])['overview']) case final text?) return text;
      }
    }
    return null;
  }

  static SheetImage? _logo(Iterable<Map<String, dynamic>> logos) {
    for (final language in ['fr', 'en', null]) {
      for (final logo in logos) {
        // Flutter ne dessine pas les SVG : [SheetImage.parse] les écarte.
        if (logo['iso_639_1'] != language) continue;
        if (SheetImage.parse(logo['file_path']) case final image?) return image;
      }
    }
    return null;
  }

  static const _regions = ['CA', 'US', 'FR'];

  static String? _movieCertificate(Map<String, dynamic> root) {
    final all = _maps(asMap(root['release_dates'])['results']).toList();
    return [
      for (final region in _regions)
        for (final entry in all)
          if (entry['iso_3166_1'] == region)
            for (final date in _maps(entry['release_dates']))
              ?asText(date['certification']),
    ].firstOrNull;
  }

  static String? _seriesCertificate(Map<String, dynamic> root) {
    final all = _maps(asMap(root['content_ratings'])['results']).toList();
    return [
      for (final region in _regions)
        for (final entry in all)
          if (entry['iso_3166_1'] == region) ?asText(entry['rating']),
    ].firstOrNull;
  }

  static List<String> _names(Iterable<Map<String, dynamic>> items) => [
    for (final item in items) ?asText(item['name']),
  ];

  static const _countries = {
    'CA': 'Canada', 'US': 'États-Unis', 'FR': 'France', 'GB': 'Royaume-Uni', //
    'BE': 'Belgique', 'CH': 'Suisse', 'DE': 'Allemagne', 'ES': 'Espagne',
    'IT': 'Italie', 'IE': 'Irlande', 'AU': 'Australie', 'JP': 'Japon',
    'NZ': 'Nouvelle-Zélande', 'KR': 'Corée du Sud', 'CN': 'Chine',
    'HK': 'Hong Kong', 'TW': 'Taïwan', 'IN': 'Inde', 'TR': 'Turquie',
    'MX': 'Mexique', 'BR': 'Brésil', 'AR': 'Argentine', 'CO': 'Colombie',
    'DK': 'Danemark', 'SE': 'Suède', 'NO': 'Norvège', 'FI': 'Finlande',
    'IS': 'Islande', 'NL': 'Pays-Bas', 'PL': 'Pologne', 'PT': 'Portugal',
    'CZ': 'Tchéquie', 'AT': 'Autriche', 'GR': 'Grèce', 'RU': 'Russie',
    'UA': 'Ukraine', 'IL': 'Israël', 'ZA': 'Afrique du Sud', 'TH': 'Thaïlande',
  };
}

/// Un épisode selon TMDB.
class EpisodeSheet {
  const EpisodeSheet({this.name, this.plot, this.still, this.duration});

  /// Par numéro d'épisode.
  static Map<int, EpisodeSheet> season(Object? json) => {
    for (final e in _maps(asMap(json)['episodes']))
      ?asInt(e['episode_number']): EpisodeSheet(
        name: switch (asText(e['name'])) {
          // « Épisode 3 » n'apprend rien : le fournisseur a peut-être mieux.
          final name? when !_generic.hasMatch(name) => name,
          _ => null,
        },
        plot: asText(e['overview']),
        still: SheetImage.parse(e['still_path']),
        duration: switch (asInt(e['runtime'])) {
          final minutes? when minutes > 0 => Duration(minutes: minutes),
          _ => null,
        },
      ),
  };

  static final _generic = RegExp(
    r'^[ée]pisode\s*\d+$',
    caseSensitive: false,
    unicode: true,
  );

  final String? name;
  final String? plot;
  final SheetImage? still;
  final Duration? duration;
}

Iterable<Map<String, dynamic>> _maps(Object? list) =>
    list is List ? list.whereType<Map<String, dynamic>>() : const [];
