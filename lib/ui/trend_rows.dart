import '../lang.dart';

import 'package:material_ui/material_ui.dart';

import '../trends/trend_window.dart';
import '../trends/trending.dart';
import '../vod/models.dart';
import 'panes.dart';
import 'pressable.dart';
import 'rows.dart';
import 'section.dart';
import 'title_actions.dart';

/// Un grand titre, et de quoi choisir la période : jour, semaine ou mois.
class WindowHeader extends StatelessWidget {
  const WindowHeader({
    super.key,
    required this.title,
    required this.window,
    required this.onChosen,
    this.loading = false,
  });

  final String title;
  final TrendWindow window;
  final void Function(TrendWindow window) onChosen;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final ThemeData(colorScheme: colors, textTheme: texts) = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 14, 24, 0),
      child: SizedBox(
        width: double.infinity,
        // Un titre trop long pour un téléphone laisse la période en dessous.
        child: Wrap(
          // À la manette, la période reste proche de la première affiche.
          alignment: SplitView.isWide(context)
              ? WrapAlignment.start
              : WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 16,
          runSpacing: 8,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              spacing: 10,
              children: [
                Flexible(
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: texts.titleLarge?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                if (loading)
                  const SizedBox.square(
                    dimension: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
              ],
            ),
            DecoratedBox(
              decoration: BoxDecoration(
                color: colors.surfaceContainer,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [for (final w in TrendWindow.values) _choice(w)],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _choice(TrendWindow choice) => Semantics(
    button: true,
    selected: choice == window,
    child: Pressable(
      onPressed: () => onChosen(choice),
      builder: (context, focused) {
        final ThemeData(colorScheme: colors, textTheme: texts) = Theme.of(
          context,
        );
        final selected = choice == window;
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
          decoration: BoxDecoration(
            color: focused
                ? colors.onSurface
                : selected
                ? colors.surfaceContainerHighest
                : null,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Text(
            choice.label,
            style: texts.labelLarge?.copyWith(
              color: focused
                  ? colors.surface
                  : selected
                  ? colors.onSurface
                  : colors.onSurfaceVariant,
            ),
          ),
        );
      },
    ),
  );
}

/// « Tendances », puis une rangée par sorte de titres. Rien sans clé TMDB.
class TrendRows extends StatelessWidget {
  const TrendRows({
    super.key,
    required this.actions,
    required this.kinds,
    this.opened,
  });

  final TitleActions actions;

  /// Seule, une rangée n'a pas besoin de dire ce qu'elle contient.
  final List<TitleKind> kinds;

  /// Où mène la flèche gauche, au bout des rangées.
  final FocusNode? opened;

  @override
  Widget build(BuildContext context) {
    final Trending(:trends) = actions.trends;
    if (!kinds.any(actions.trends.shows)) return const SizedBox.shrink();
    final shown = [
      for (final kind in kinds)
        if (actions.trends.of(kind).isNotEmpty) kind,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        WindowHeader(
          title: tr('Tendances', 'Trending'),
          window: trends.window,
          loading: trends.loading,
          onChosen: trends.choose,
        ),
        if (shown.isEmpty &&
            !trends.loading &&
            kinds.any((k) => actions.trends.windowOf(k) != null))
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 12, 24, 8),
            child: Text(
              tr(
                'Rien à montrer pour cette période.',
                'Nothing to show for this period.',
              ),
            ),
          ),
        for (final kind in shown)
          SectionTheme(
            Section.of(kind),
            child: PosterRow(
              // Une autre période recommence au début de la rangée.
              key: ValueKey((kind, actions.trends.windowOf(kind))),
              title: kinds.length == 1 ? null : kindName(kind),
              posters: [
                for (final t in actions.trends.of(kind))
                  ('${t.versions.first.id}', actions.trending(context, t)),
              ],
              opened: opened,
            ),
          ),
      ],
    );
  }
}

String kindName(TitleKind kind) =>
    kind == TitleKind.series ? tr('Séries', 'Series') : tr('Films', 'Movies');
