import '../lang.dart';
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
    this.plot,
    this.image,
    this.video,
    this.audio,
  });

  final int id;
  final int season;
  final int number;
  final String? title;
  final String? extension;
  final Duration? duration;
  final String? plot;
  final String? image;
  final String? video;
  final String? audio;

  /// « S1 É3 ».
  String get label => tr('S$season É$number', 'S$season E$number');
}

/// Ce que le fournisseur dit d'un film ou d'une série. Souvent presque rien.
class TitleInfo {
  const TitleInfo({
    this.plot,
    this.genre,
    this.cast,
    this.director,
    this.score,
    this.duration,
    this.backdrop,
    this.tmdbId,
    this.video,
    this.audio,
  });

  factory TitleInfo.fromJson(Object? json) {
    final info = asMap(asMap(json)['info']);
    final score = double.tryParse('${info['rating']}') ?? 0;
    final tmdbId = asInt(info['tmdb_id'] ?? info['tmdb']) ?? 0;
    return TitleInfo(
      plot: asText(info['plot'] ?? info['description']),
      genre: asText(info['genre']),
      cast: asText(info['cast'] ?? info['actors']),
      director: asText(info['director']),
      score: score > 0 && score <= 10 ? (score * 10).round() : null,
      duration: _duration(info),
      backdrop: switch (info['backdrop_path']) {
        final List<dynamic> all => all.map(_webImage).nonNulls.firstOrNull,
        final other => _webImage(other),
      },
      tmdbId: tmdbId > 0 ? tmdbId : null,
      video: _video(asMap(info['video'])),
      audio: _audio(asMap(info['audio'])),
    );
  }

  final String? plot;
  final String? genre;
  final String? cast;
  final String? director;

  /// Sur 100.
  final int? score;
  final Duration? duration;
  final String? backdrop;
  final int? tmdbId;

  /// « 4K, HEVC ».
  final String? video;

  /// « Anglais, Dolby Digital Plus 5.1 ».
  final String? audio;

  static String? _video(Map<String, dynamic> json) {
    final width = asInt(json['width']) ?? 0;
    final codec = asText(json['codec_name']);
    final parts = [
      if (width >= 3200)
        '4K'
      else if (width >= 1800)
        'Full HD'
      else if (width >= 1200)
        'HD'
      else if (width > 0)
        'SD',
      if (codec != null) _codecs[codec] ?? codec.toUpperCase(),
    ];
    return parts.isEmpty ? null : parts.join(', ');
  }

  static String? _audio(Map<String, dynamic> json) {
    final codec = asText(json['codec_name']);
    final language = asText(asMap(json['tags'])['language']);
    final channels = switch (asInt(json['channels'])) {
      8 => ' 7.1',
      6 => ' 5.1',
      2 => tr(' stéréo', ' stereo'),
      _ => '',
    };
    final parts = [
      ?_languages[language],
      if (codec != null) '${_codecs[codec] ?? codec.toUpperCase()}$channels',
    ];
    return parts.isEmpty ? null : parts.join(', ');
  }

  static const _codecs = {
    'eac3': 'Dolby Digital Plus',
    'ac3': 'Dolby Digital',
    'truehd': 'Dolby TrueHD',
  };
  static Map<String, String> get _languages => {
    'eng': tr('Anglais', 'English'),
    'en': tr('Anglais', 'English'),
    'fre': tr('Français', 'French'),
    'fra': tr('Français', 'French'), //
    'fr': tr('Français', 'French'),
    'spa': tr('Espagnol', 'Spanish'),
    'es': tr('Espagnol', 'Spanish'),
    'ita': tr('Italien', 'Italian'),
    'ger': tr('Allemand', 'German'),
    'deu': tr('Allemand', 'German'),
    'por': tr('Portugais', 'Portuguese'),
    'ara': tr('Arabe', 'Arabic'),
    'jpn': tr('Japonais', 'Japanese'),
    'kor': tr('Coréen', 'Korean'),
    'tur': tr('Turc', 'Turkish'),
    'rus': tr('Russe', 'Russian'),
  };
}

/// Fiche d'une série : tous ses épisodes, dans l'ordre.
class SeriesDetails {
  const SeriesDetails({
    this.info = const TitleInfo(),
    this.episodes = const [],
  });

  factory SeriesDetails.fromJson(Object? json) {
    final root = asMap(json);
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
          for (final (i, item) in value.indexed) ?_episode(asMap(item), key, i),
    ];
    episodes.sort(
      (a, b) => a.season != b.season
          ? a.season.compareTo(b.season)
          : a.number.compareTo(b.number),
    );
    return SeriesDetails(info: TitleInfo.fromJson(root), episodes: episodes);
  }

  static Episode? _episode(Map<String, dynamic> json, String season, int i) {
    final id = asInt(json['id']);
    if (id == null) return null;
    final info = TitleInfo.fromJson(json);
    return Episode(
      id: id,
      season: asInt(json['season']) ?? asInt(season) ?? 1,
      number: asInt(json['episode_num']) ?? i + 1,
      title: cleanTitle(asText(json['title'])),
      extension: _extension(json),
      duration: info.duration,
      plot: info.plot,
      image: _webImage(asMap(json['info'])['movie_image']),
      video: info.video,
      audio: info.audio,
    );
  }

  /// « EN - La série 4K (2022) - S01E02 - Le titre » : la fin seulement.
  static String? cleanTitle(String? text) {
    if (text == null) return null;
    final code = _code.firstMatch(text);
    return code == null ? text : asText(text.substring(code.end));
  }

  static final _code = RegExp(
    r'\bS\d{1,3}\s*E\d{1,4}\b[\s\-:.|]*',
    caseSensitive: false,
  );

  final TitleInfo info;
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

String? _webImage(Object? value) {
  final text = asText(value);
  return text != null && text.startsWith(RegExp('https?://')) ? text : null;
}

/// Finit dans une adresse : lettres et chiffres seulement.
String? _extension(Map<String, dynamic> json) {
  final text = asText(json['container_extension']);
  return text != null && RegExp(r'^\w{1,5}$').hasMatch(text) ? text : null;
}

Duration? _duration(Map<String, dynamic> info) {
  final seconds = asInt(info['duration_secs']);
  return seconds == null || seconds <= 0 ? null : Duration(seconds: seconds);
}
