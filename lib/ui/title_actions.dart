import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../vod/models.dart';
import '../vod/vod_catalog.dart';
import '../vod/watching.dart';
import '../xtream/client.dart';
import 'film_screen.dart';
import 'movie_screen.dart';
import 'poster_grid.dart';
import 'series_screen.dart';

/// Ce que font les affiches, à l'accueil comme dans les sections.
class TitleActions {
  const TitleActions({
    required this.client,
    required this.catalog,
    required this.watching,
  });

  final XtreamClient client;
  final VodCatalog catalog;
  final Watching watching;

  Poster poster(BuildContext context, VodTitle title) => (
    title: title.name,
    subtitle: title.year,
    image: title.poster,
    progress: null,
    onPressed: () => _open(context, title),
    onLongPress: null,
  );

  Poster started(BuildContext context, Progress progress) {
    final left = progress.duration - progress.position;
    final episode = progress.item.episode?.label;
    final rest = progress.duration > Duration.zero && !progress.finished
        // La barre de progression dit le reste.
        ? episode == null
              ? 'Reste ${spoken(left)}'
              : spoken(left)
        : null;
    return (
      title: _short(progress.item.title.name),
      subtitle: [?episode, ?rest].join(' · '),
      image: progress.item.title.poster,
      progress: rest == null ? null : progress.share,
      onPressed: () => unawaited(_resume(context, progress)),
      onLongPress: () {
        unawaited(watching.remove(progress.item));
        _tell(context, '${progress.item.title.name} : retiré de la liste.');
      },
    );
  }

  /// « EN - Titre » : ici, on sait déjà quelle version on regarde.
  static String _short(String name) =>
      name.replaceFirst(RegExp(r'^[A-Z0-9+]{2,5}\s*[-|:]\s+(?=\S)'), '');

  void _open(BuildContext context, VodTitle title) => _push(
    context,
    title.kind == TitleKind.movie
        ? MovieScreen(
            movie: title,
            client: client,
            catalog: catalog,
            watching: watching,
          )
        : SeriesScreen(
            series: title,
            client: client,
            catalog: catalog,
            watching: watching,
          ),
  );

  /// Un clic, et ça joue. Si le fournisseur a changé, les numéros aussi : on
  /// passe par la fiche du titre retrouvé.
  Future<void> _resume(BuildContext context, Progress progress) async {
    final title = await watching.locate(progress);
    if (!context.mounted) return;
    if (title == null) {
      _tell(
        context,
        '« ${progress.item.title.name} » est introuvable chez ce '
        'fournisseur.',
      );
    } else if (identical(title, progress.item.title) && !progress.finished) {
      _push(
        context,
        FilmScreen(
          item: progress.item,
          client: client,
          catalog: catalog,
          watching: watching,
        ),
      );
    } else {
      _open(context, title);
    }
  }

  static void _push(BuildContext context, Widget screen) => unawaited(
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => screen)),
  );

  static void _tell(BuildContext context, String message) =>
      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(SnackBar(content: Text(message)));
}
