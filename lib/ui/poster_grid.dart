import 'package:material_ui/material_ui.dart';

import 'panes.dart';
import 'pressable.dart';

typedef Poster = ({
  String title,
  String? subtitle,
  String? image,

  /// Part déjà regardée, de 0 à 1.
  double? progress,

  /// Pastille dans le coin, « Nouvel épisode ».
  String? badge,
  VoidCallback onPressed,
  VoidCallback? onLongPress,
});

/// Affiches en grille. Flèche gauche dans la première colonne : retour à
/// [opened].
class PosterGrid extends StatelessWidget {
  const PosterGrid({
    super.key,
    required this.count,
    required this.poster,
    this.opened,
    this.autofocus = true,
  });

  static const _width = 118.0;
  static const _gap = 14.0;
  static const _textHeight = 42.0;

  final int count;
  final Poster Function(int index) poster;
  final FocusNode? opened;
  final bool autofocus;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final room = constraints.maxWidth - 2 * _gap;
      final columns = ((room + _gap) / (_width + _gap)).floor().clamp(3, 20);
      final width = (room - (columns - 1) * _gap) / columns;
      return GridView.builder(
        padding: const EdgeInsets.all(_gap),
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: columns,
          crossAxisSpacing: _gap,
          mainAxisSpacing: _gap,
          mainAxisExtent: width * 1.5 + _textHeight,
        ),
        itemCount: count,
        itemBuilder: (_, i) {
          final tile = PosterTile(poster(i), autofocus: autofocus && i == 0);
          return i % columns == 0
              ? BackToOpened(opened: opened, child: tile)
              : tile;
        },
      );
    },
  );
}

class PosterTile extends StatelessWidget {
  const PosterTile(this.poster, {super.key, this.autofocus = false});

  /// Pour les rangées de l'accueil.
  static const size = Size(132, 132 * 1.5 + PosterGrid._textHeight);

  final Poster poster;
  final bool autofocus;

  @override
  Widget build(BuildContext context) => Pressable(
    onPressed: poster.onPressed,
    onLongPress: poster.onLongPress,
    autofocus: autofocus,
    builder: (context, focused) {
      final ThemeData(colorScheme: colors, textTheme: texts) = Theme.of(
        context,
      );
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Container(
              foregroundDecoration: BoxDecoration(
                border: focused
                    ? Border.all(color: colors.onSurface, width: 4)
                    : null,
                borderRadius: BorderRadius.circular(10),
              ),
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(10),
              ),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  PosterImage(poster.image, title: poster.title),
                  if (poster.badge case final badge?)
                    Align(
                      alignment: Alignment.topLeft,
                      child: Container(
                        margin: const EdgeInsets.all(6),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: colors.primary,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          badge,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: texts.labelSmall?.copyWith(
                            color: colors.onPrimary,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                  if (poster.progress case final progress?)
                    Align(
                      alignment: Alignment.bottomCenter,
                      child: Padding(
                        padding: const EdgeInsets.all(8),
                        child: LinearProgressIndicator(
                          value: progress,
                          minHeight: 5,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          SizedBox(
            height: PosterGrid._textHeight,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(4, 4, 4, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    poster.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: texts.bodyMedium?.copyWith(
                      fontWeight: focused ? FontWeight.bold : null,
                    ),
                  ),
                  if (poster.subtitle case final subtitle?)
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: texts.bodySmall?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      );
    },
  );
}

/// Affiche, ou le titre en toutes lettres quand elle manque.
class PosterImage extends StatelessWidget {
  const PosterImage(this.url, {super.key, required this.title});

  final String? url;
  final String title;

  @override
  Widget build(BuildContext context) {
    final missing = ColoredBox(
      color: Theme.of(context).colorScheme.surfaceContainerHigh,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Text(
            title,
            textAlign: TextAlign.center,
            maxLines: 5,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ),
    );
    return switch (url) {
      final url? => Image.network(
        url,
        fit: BoxFit.cover,
        // Les affiches d'origine sont énormes, et la mémoire va à la réserve.
        cacheHeight: 360,
        // Une affiche lente à venir ne laisse pas un trou.
        frameBuilder: (_, child, frame, _) => frame == null ? missing : child,
        errorBuilder: (_, _, _) => missing,
      ),
      null => missing,
    };
  }
}
