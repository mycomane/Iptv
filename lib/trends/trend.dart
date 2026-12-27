import '../catalog/channel_name.dart';
import '../vod/models.dart';
import '../xtream/models.dart';

/// Un titre populaire cette semaine, sous tous les noms qu'on lui connaît.
class Trend {
  const Trend({required this.id, required this.names, this.released});

  static Trend? fromTmdb(Map<String, dynamic> json) {
    final id = asInt(json['id']);
    final names = {
      ?asText(json['title'] ?? json['name']),
      ?asText(json['original_title'] ?? json['original_name']),
    };
    if (id == null || names.isEmpty) return null;
    return Trend(
      id: id,
      names: [...names],
      released: DateTime.tryParse(
        asText(json['release_date'] ?? json['first_air_date']) ?? '',
      ),
    );
  }

  static Trend fromJson(Map<String, dynamic> json) => Trend(
    id: json['id'] as int,
    names: (json['names'] as List).cast(),
    released: DateTime.tryParse(json['released'] as String? ?? ''),
  );

  final int id;

  /// Le nom français d'abord.
  final List<String> names;
  final DateTime? released;

  Trend withNamesOf(Trend other) => Trend(
    id: id,
    names: [
      ...{...names, ...other.names},
    ],
    released: released ?? other.released,
  );

  Map<String, Object?> toJson() => {
    'id': id,
    'names': names,
    'released': released?.toIso8601String(),
  };

  /// Sans traduction française, TMDB donne le nom d'origine, parfois en
  /// japonais ou en arabe : le nom anglais se lit mieux.
  String get name => names.firstWhere(
    (n) => _latin.hasMatch(n) && !_otherScript.hasMatch(n),
    orElse: () => names.first,
  );

  /// Les versions en français, puis multilingues, puis en anglais, puis sans
  /// langue indiquée; la meilleure image d'abord. Les autres langues sont
  /// écartées. [categories] : le nom de chaque catégorie, qui dit parfois la
  /// langue quand le titre ne la dit pas.
  List<VodTitle> versionsFrom(
    Iterable<VodTitle> titles,
    Map<String, String> categories,
  ) {
    final kept = [
      for (final title in titles)
        if (_language(title, categories[title.categoryId]) case final rank?)
          (title: title, rank: rank, name: ChannelName.parse(title.name)),
    ];
    kept.sort((a, b) {
      final byLanguage = a.rank.compareTo(b.rank);
      return byLanguage != 0
          ? byLanguage
          : b.name.quality.compareTo(a.name.quality);
    });
    return [for (final k in kept) k.title];
  }

  int? _language(VodTitle title, String? category) {
    final own = {for (final base in bases) ...base.split(' ')};
    for (final (text, titled) in [
      (title.name, true),
      if (category != null) (category, false),
    ]) {
      final name = ChannelName.parse(text);
      final marks = {
        ?name.country,
        ...name.words.where((w) => !titled || !own.contains(w)),
      };
      if (marks.any(_french.contains)) return 0;
      if (marks.any(const {'multi', 'multisub'}.contains)) return 1;
      if (_foreignCodes.contains(name.country) ||
          !titled && marks.any(_foreignWords.contains)) {
        return null;
      }
      if (marks.any(_english.contains)) return 2;
      if (_otherScript.hasMatch(text)) return null;
    }
    return 3;
  }

  static final _latin = RegExp(r'\p{Script=Latin}|\d', unicode: true);
  static final _otherScript = RegExp(
    r'(?!\p{Script=Latin})\p{L}',
    unicode: true,
  );
  static const _french = {
    'fr', 'fra', 'qc', 'vf', 'vff', 'vfq', 'vostfr', 'french', //
    'truefrench', 'france', 'francais', 'quebec',
  };
  static const _english = {'en', 'eng', 'us', 'uk', 'gb', 'ca', 'english'};

  static const _foreignCodes = {
    'ar', 'ara', 'tr', 'tur', 'de', 'ger', 'es', 'esp', 'spa', 'it', 'ita', //
    'pt', 'por', 'br', 'nl', 'be', 'pl', 'pol', 'ru', 'rus', 'ro', 'gr', 'al',
    'alb', 'bg', 'hu', 'cz', 'sk', 'se', 'sw', 'swe', 'no', 'nor', 'dk', 'da',
    'fi', 'fin', 'ir', 'fa', 'per', 'in', 'ind', 'hi', 'hin', 'pk', 'il', 'he',
    'jp', 'ja', 'kr', 'ko', 'cn', 'zh', 'vn', 'th', 'ku', 'mx', 'lat', 'la',
    'ex', 'yu', 'hr', 'rs', 'sr', 'ua', 'ph', 'so', 'af', 'am',
  };
  static const _foreignWords = {
    'arabic', 'arab', 'arabe', 'turkish', 'turk', 'turkey', 'german', //
    'germany', 'deutsch', 'spanish', 'spain', 'espanol', 'latino', 'italian',
    'italy', 'italia', 'portuguese', 'portugal', 'brazil', 'brasil', 'dutch',
    'nederland', 'netherlands', 'polish', 'poland', 'polska', 'russian',
    'russia', 'romanian', 'romania', 'greek', 'greece', 'albanian', 'albania',
    'bulgarian', 'hungarian', 'czech', 'swedish', 'sweden', 'norwegian',
    'norway', 'danish', 'denmark', 'finnish', 'finland', 'nordic', 'persian',
    'iran', 'farsi', 'indian', 'india', 'hindi', 'bollywood', 'tamil',
    'telugu', 'punjabi', 'pakistan', 'urdu', 'hebrew', 'israel', 'korean',
    'chinese', 'kurdish', 'filipino',
  };

  /// Les noms, écrits comme ceux de la copie locale. Le préfixe évite que
  /// « Saw: … » passe pour un pays.
  Set<String> get bases => {
    for (final name in names)
      if (ChannelName.parse('fr| $name').base case final base
          when base.isNotEmpty)
        base,
  };

  /// Vrai si [title], dont le nom commence par [base], est bien ce titre et non
  /// une suite ou un vieux film du même nom.
  bool matches(VodTitle title, String base) {
    final rest = ChannelName.parse(title.name).base
        .substring(base.length)
        .split(' ')
        .where((w) => w.isNotEmpty && !_tags.contains(w))
        .toList();
    if (rest.length > 1) return false;
    final written = rest.isEmpty ? null : _year.stringMatch(rest.single);
    if (rest.isNotEmpty && written == null) return false;
    final released = this.released;
    if (released == null) return true;
    final year = int.tryParse(written ?? title.year ?? '');
    if (year != null) return (year - released.year).abs() <= 1;
    // Sans année : un vieux film du même nom était là avant la sortie.
    return title.added == 0 ||
        title.added * 1000 >
            released.subtract(const Duration(days: 60)).millisecondsSinceEpoch;
  }

  /// [base] sans l'année ni les ajouts de la fin, pour une recherche.
  static String withoutTags(String base) {
    final words = base.split(' ');
    while (words.length > 1 &&
        (_tags.contains(words.last) || _year.hasMatch(words.last))) {
      words.removeLast();
    }
    return words.join(' ');
  }

  static final _year = RegExp(r'^(19|20)\d\d$');

  /// Ce que les fournisseurs ajoutent après le titre.
  static const _tags = {
    'us', 'uk', 'gb', 'ca', 'fr', 'en', 'qc', 'multi', 'multisub', 'sub', //
    'subs', 'vf', 'vff', 'vfq', 'vo', 'vost', 'vostfr', 'french', 'truefrench',
    'english', 'cam', 'ts', 'imax', 'dv',
  };
}
