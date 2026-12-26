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

  static final _year = RegExp(r'^(19|20)\d\d$');

  /// Ce que les fournisseurs ajoutent après le titre.
  static const _tags = {
    'us', 'uk', 'gb', 'ca', 'fr', 'en', 'qc', 'multi', 'multisub', 'sub', //
    'subs', 'vf', 'vff', 'vfq', 'vo', 'vost', 'vostfr', 'french', 'truefrench',
    'english', 'cam', 'ts', 'imax', 'dv',
  };
}
