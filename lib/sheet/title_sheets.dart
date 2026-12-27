import '../catalog/channel_name.dart';
import '../trends/trend.dart';
import '../trends/trends.dart';
import '../vod/models.dart';
import '../xtream/models.dart';
import 'title_sheet.dart';

/// Trouve les fiches sur TMDB, avec la clé des tendances. Sans clé ou sans
/// réponse, `null` : il reste ce que dit le fournisseur.
class TitleSheets {
  TitleSheets(this._trends);

  static const _maxKept = 60;

  final Trends _trends;

  /// Les dernières réponses : revenir sur une fiche ne coûte rien.
  final _kept = <String, Object>{};

  /// [id] : le numéro TMDB, quand on le connaît déjà.
  Future<TitleSheet?> of(VodTitle title, {int? id}) async {
    final known = id == null ? null : await _sheet(title.kind, id);
    if (known != null) return known;
    final found = await _search(title);
    return found == null || found == id ? null : _sheet(title.kind, found);
  }

  Future<Map<int, EpisodeSheet>> season(int series, int season) async =>
      EpisodeSheet.season(
        // Presque rien n'est traduit pour le Québec à ce niveau.
        await _ask('tv/$series/season/$season', {'language': 'fr-FR'}),
      );

  Future<TitleSheet?> _sheet(
    TitleKind kind,
    int id,
  ) async => TitleSheet.fromTmdb(
    kind,
    await _ask('${_type(kind)}/$id', {
      'language': 'fr-CA',
      'include_image_language': 'fr,en,null',
      'append_to_response':
          'credits,images,translations,recommendations,similar,'
          '${kind == TitleKind.movie ? 'release_dates' : 'content_ratings'}',
    }),
  );

  /// Le nom du fournisseur ne suffit pas : l'année doit aller aussi.
  Future<int?> _search(VodTitle title) async {
    final base = ChannelName.parse(title.name).base;
    final words = Trend.withoutTags(base);
    if (words.isEmpty) return null;
    final answers = await Future.wait([
      for (final language in ['fr-CA', 'en-US'])
        _ask('search/${_type(title.kind)}', {
          'language': language,
          'query': words,
        }),
    ]);
    final found = <int, Trend>{};
    for (final answer in answers) {
      final results = asMap(answer)['results'];
      if (results is! List) continue;
      for (final item in results.whereType<Map<String, dynamic>>()) {
        if (Trend.fromTmdb(item) case final trend?) {
          found[trend.id] = found[trend.id]?.withNamesOf(trend) ?? trend;
        }
      }
    }
    for (final trend in found.values) {
      final named = trend.bases.where(
        (b) => base == b || base.startsWith('$b '),
      );
      if (named.any((b) => trend.matches(title, b))) return trend.id;
    }
    return null;
  }

  static String _type(TitleKind kind) =>
      kind == TitleKind.movie ? 'movie' : 'tv';

  Future<Object?> _ask(String path, Map<String, String> query) async {
    final name = '$path $query';
    final kept = _kept.remove(name);
    final answer = kept ?? await _trends.ask(path, query);
    if (answer == null) return null;
    if (_kept.length >= _maxKept) _kept.remove(_kept.keys.first);
    return _kept[name] = answer;
  }
}
