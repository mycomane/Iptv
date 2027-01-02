import '../lang.dart';

import 'package:material_ui/material_ui.dart';

import '../vod/my_list.dart';
import '../vod/watching.dart';
import 'movable_row.dart';
import 'panes.dart';
import 'poster_grid.dart';
import 'rows.dart';
import 'title_actions.dart';

/// « Ma liste » : les films ou les séries gardés, dans l'ordre choisi.
class SavedTitlesRow extends StatelessWidget {
  const SavedTitlesRow({
    super.key,
    required this.title,
    required this.saved,
    required this.actions,
    this.opened,
  });

  final String title;

  /// Tous de la même sorte.
  final List<SavedTitle> saved;
  final TitleActions actions;

  /// Où mène la flèche gauche, au bout de la rangée.
  final FocusNode? opened;

  @override
  Widget build(BuildContext context) => LabeledRow(
    title: title,
    height: PosterTile.size.height,
    child: MovableRow(
      ids: [for (final s in saved) VodItem.groupKeyOf(s.title)],
      width: PosterTile.size.width,
      gap: 14,
      padding: rowSide,
      nameOf: (i) => plainName(saved[i].title.name),
      removeLabel: tr('Retirer de Ma liste', 'Remove from My List'),
      card: (i, card) => BackToOpened(
        // Une carte qu'on déplace garde les flèches pour elle.
        opened: i == 0 && card.drop == null ? opened : null,
        child: PosterTile(actions.saved(context, saved[i], card)),
      ),
      onMove: (from, to) =>
          actions.myList.move(saved.first.title.kind, from, to),
      onRemove: (i) => actions.myList.toggle(saved[i].title),
    ),
  );
}
