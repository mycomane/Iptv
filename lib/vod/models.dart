import '../xtream/models.dart';

enum TitleKind { movie, series }

/// Un film ou une série, tel que les listes du fournisseur le décrivent.
class VodTitle {
  const VodTitle({
    required this.kind,
    required this.id,
    required this.name,
    this.categoryId,
    this.poster,
    this.year,
    this.extension,
    this.added = 0,
  });

  static VodTitle? movie(Map<String, dynamic> json) =>
      _fromJson(TitleKind.movie, json, 'stream_id', 'stream_icon', 'added');

  static VodTitle? series(Map<String, dynamic> json) =>
      _fromJson(TitleKind.series, json, 'series_id', 'cover', 'last_modified');

  static VodTitle? _fromJson(
    TitleKind kind,
    Map<String, dynamic> json,
    String id,
    String poster,
    String added,
  ) {
    final number = asInt(json[id]);
    final name = asText(json['name']);
    if (number == null || name == null) return null;
    final released = asText(
      json['year'] ?? json['releaseDate'] ?? json['release_date'],
    );
    return VodTitle(
      kind: kind,
      id: number,
      name: name,
      categoryId: asText(json['category_id']),
      poster: asText(json[poster]),
      year: _year.firstMatch(released ?? '')?[0],
      extension: _extension(json),
      added: asInt(json[added]) ?? 0,
    );
  }

  static final _year = RegExp(r'\b(19|20)\d\d\b');

  final TitleKind kind;
  final int id;
  final String name;
  final String? categoryId;
  final String? poster;
  final String? year;

  /// Format du fichier d'un film (« mkv », « mp4 »).
  final String? extension;

  /// Date d'ajout, en secondes.
  final int added;
}

class Episode {
  const Episode({
    required this.id,
    required this.season,
    required this.number,
    this.title,
    this.extension,
    this.duration,
  });

  final int id;
  final int season;
  final int number;
  final String? title;
  final String? extension;
  final Duration? duration;

  /// « S1 É3 ».
  String get label => 'S$season É$number';
}

/// Fiche d'un film, demandée à l'ouverture.
class MovieDetails {
  const MovieDetails({this.plot, this.genre, this.duration});

  factory MovieDetails.fromJson(Object? json) {
    final info = _map(_map(json)['info']);
    return MovieDetails(
      plot: asText(info['plot'] ?? info['description']),
      genre: asText(info['genre']),
      duration: _duration(info),
    );
  }

  final String? plot;
  final String? genre;
  final Duration? duration;
}

/// Fiche d'une série : tous ses épisodes, dans l'ordre.
class SeriesDetails {
  const SeriesDetails({this.plot, this.episodes = const []});

  factory SeriesDetails.fromJson(Object? json) {
    final root = _map(json);
    // Une carte par saison, ou une simple liste quand les saisons se suivent.
    final seasons = switch (root['episodes']) {
      final Map<String, dynamic> map => map.entries,
      final List<dynamic> list when list.isNotEmpty =>
        list.first is List
            ? list.indexed.map((s) => MapEntry('${s.$1 + 1}', s.$2 as Object?))
            : [MapEntry('1', list as Object?)],
      _ => const <MapEntry<String, Object?>>[],
    };
    final episodes = <Episode>[
      for (final MapEntry(:key, :value) in seasons)
        if (value is List)
          for (final (i, item) in value.indexed) ?_episode(_map(item), key, i),
    ];
    episodes.sort(
      (a, b) => a.season != b.season
          ? a.season.compareTo(b.season)
          : a.number.compareTo(b.number),
    );
    return SeriesDetails(
      plot: asText(_map(root['info'])['plot']),
      episodes: episodes,
    );
  }

  static Episode? _episode(Map<String, dynamic> json, String season, int i) {
    final id = asInt(json['id']);
    if (id == null) return null;
    return Episode(
      id: id,
      season: asInt(json['season']) ?? asInt(season) ?? 1,
      number: asInt(json['episode_num']) ?? i + 1,
      title: asText(json['title']),
      extension: _extension(json),
      duration: _duration(_map(json['info'])),
    );
  }

  final String? plot;
  final List<Episode> episodes;

  List<int> get seasons => {for (final e in episodes) e.season}.toList();

  Episode? find(int season, int number) => episodes
      .where((e) => e.season == season && e.number == number)
      .firstOrNull;

  Episode? after(int season, int number) => episodes
      .where(
        (e) => e.season > season || (e.season == season && e.number > number),
      )
      .firstOrNull;
}

// PHP envoie une liste vide à la place d'une carte vide.
Map<String, dynamic> _map(Object? value) =>
    value is Map<String, dynamic> ? value : const {};

/// Finit dans une adresse : lettres et chiffres seulement.
String? _extension(Map<String, dynamic> json) {
  final text = asText(json['container_extension']);
  return text != null && RegExp(r'^\w{1,5}$').hasMatch(text) ? text : null;
}

Duration? _duration(Map<String, dynamic> info) {
  final seconds = asInt(info['duration_secs']);
  return seconds == null || seconds <= 0 ? null : Duration(seconds: seconds);
}
