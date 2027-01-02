import '../lang.dart';

import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../sheet/title_sheets.dart';
import '../trends/trending.dart';
import '../vod/models.dart';
import '../vod/my_list.dart';
import '../vod/new_episodes.dart';
import '../vod/vod_catalog.dart';
import '../vod/watching.dart';
import '../xtream/client.dart';
import 'card_menu.dart';
import 'film_screen.dart';
import 'movable_row.dart';
import 'movie_screen.dart';
import 'poster_grid.dart';
import 'section.dart';
import 'series_screen.dart';
import 'shop_screen.dart';

/// Ce que font les affiches, à l'accueil comme dans les sections.
class TitleActions {
  const TitleActions({
    required this.client,
    required this.catalog,
    required this.watching,
    required this.myList,
    required this.news,
    required this.sheets,
    required this.trends,
  });

  final XtreamClient client;
  final VodCatalog catalog;
  final Watching watching;
  final MyList myList;
  final NewEpisodes news;

  String? _badge(VodTitle title) =>
      news.has(title) ? tr('Nouvel épisode', 'New episode') : null;
  final TitleSheets sheets;
  final Trending trends;

  Poster poster(BuildContext context, VodTitle title) => (
    title: title.name,
    subtitle: title.year,
    image: title.poster,
    progress: null,
    badge: null,
    onPressed: () => _open(context, title),
    onLongPress: () => unawaited(_toggle(context, title)),
  );

  Poster saved(BuildContext context, SavedTitle saved, MovableCard actions) => (
    title: shortName(saved.title.name),
    subtitle: saved.title.year,
    image: saved.title.poster,
    progress: null,
    badge: _badge(saved.title),
    onPressed: actions.drop ?? () => unawaited(_openSaved(context, saved)),
    onLongPress: actions.onLongPress,
  );

  Future<void> _toggle(BuildContext context, VodTitle title) async {
    if (await myList.contains(title).first) {
      if (!context.mounted) return;
      final action = await cardMenu(
        context,
        title: plainName(title.name),
        removeLabel: tr('Retirer de Ma liste', 'Remove from My List'),
      );
      if (action != CardAction.remove) return;
    }
    final added = await myList.toggle(title);
    if (!context.mounted) return;
    _tell(
      context,
      tr(
        '${plainName(title.name)} : '
            '${added ? 'ajouté à Ma liste' : 'retiré de Ma liste'}.',
        '${plainName(title.name)}: ${added ? 'added to My List' : 'removed from My List'}.',
      ),
    );
  }

  Future<void> _openSaved(BuildContext context, SavedTitle saved) async {
    final title = await myList.locate(saved);
    if (!context.mounted) return;
    title == null ? _missing(context, saved.title) : _open(context, title);
  }

  Poster trending(BuildContext context, AvailableTrend trend) {
    final versions = trend.versions;
    return (
      title: trend.name,
      subtitle: versions.length > 1
          ? '${versions.length} versions'
          : versions.first.year,
      image: versions.map((v) => v.poster).nonNulls.firstOrNull,
      progress: null,
      badge: null,
      onPressed: () => versions.length > 1
          ? unawaited(_chooseVersion(context, trend))
          : _open(context, versions.first, tmdbId: trend.id),
      onLongPress: null,
    );
  }

  Future<void> _chooseVersion(
    BuildContext context,
    AvailableTrend trend,
  ) async {
    final chosen = await showDialog<VodTitle>(
      context: context,
      builder: (context) => SimpleDialog(
        title: Text(trend.name),
        children: [
          for (final (i, version) in trend.versions.indexed)
            ListTile(
              autofocus: i == 0,
              title: Text(version.name),
              onTap: () => Navigator.of(context).pop(version),
            ),
        ],
      ),
    );
    if (chosen != null && context.mounted) {
      _open(context, chosen, tmdbId: trend.id);
    }
  }

  Poster started(BuildContext context, Progress progress) {
    final left = progress.duration - progress.position;
    final episode = progress.item.episode?.label;
    final rest = progress.duration > Duration.zero && !progress.finished
        // La barre de progression dit le reste.
        ? episode == null
              ? tr('Reste ${spoken(left)}', '${spoken(left)} left')
              : spoken(left)
        : null;
    return (
      title: shortName(progress.item.title.name),
      subtitle: [?episode, ?rest].join(' · '),
      image: progress.item.title.poster,
      progress: rest == null ? null : progress.share,
      badge: _badge(progress.item.title),
      onPressed: () => unawaited(_resume(context, progress)),
      onLongPress: () => unawaited(_forget(context, progress.item)),
    );
  }

  Future<void> _forget(BuildContext context, VodItem item) async {
    final action = await cardMenu(
      context,
      title: plainName(item.title.name),
      removeLabel: tr(
        'Retirer de Continuer à regarder',
        'Remove from Continue watching',
      ),
    );
    if (action == CardAction.remove) await watching.remove(item);
  }

  Future<void> play(
    BuildContext context,
    VodItem item, {
    bool fromStart = false,
  }) async {
    if (!await mayWatch(context) || !context.mounted) return;
    _push(
      context,
      item.title.kind,
      FilmScreen(
        item: item,
        client: client,
        catalog: catalog,
        watching: watching,
        myList: myList,
        fromStart: fromStart,
      ),
    );
  }

  void _open(BuildContext context, VodTitle title, {int? tmdbId}) => _push(
    context,
    title.kind,
    title.kind == TitleKind.movie
        ? MovieScreen(movie: title, actions: this, tmdbId: tmdbId)
        : SeriesScreen(series: title, actions: this, tmdbId: tmdbId),
  );

  /// Un clic, et ça joue. Si le fournisseur a changé, les numéros aussi : on
  /// passe par la fiche du titre retrouvé.
  Future<void> _resume(BuildContext context, Progress progress) async {
    final title = await watching.locate(progress);
    if (!context.mounted) return;
    if (title == null) {
      _missing(context, progress.item.title);
    } else if (identical(title, progress.item.title) && !progress.finished) {
      play(context, progress.item);
    } else {
      _open(context, title);
    }
  }

  static void _missing(BuildContext context, VodTitle title) => _tell(
    context,
    tr(
      '« ${title.name} » est introuvable chez ce fournisseur.',
      '“${title.name}” can’t be found with this provider.',
    ),
  );

  static void _push(BuildContext context, TitleKind kind, Widget screen) =>
      unawaited(
        Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => SectionTheme(Section.of(kind), child: screen),
          ),
        ),
      );

  static void _tell(BuildContext context, String message) =>
      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(SnackBar(content: Text(message)));
}

/// Sans « EN - » : là où l'on sait déjà quelle version on regarde.
String shortName(String name) =>
    name.replaceFirst(RegExp(r'^[A-Z0-9+]{2,5}\s*[-|:]\s+(?=\S)'), '');

/// Le titre seul, sans version, année ni pays : « Le film ».
String plainName(String name) {
  final short = shortName(name);
  final plain = short.replaceFirst(
    RegExp(r'(\s*\((?:\d{4}|[A-Z]{2})\))+\s*$'),
    '',
  );
  return plain.isEmpty ? short : plain;
}
