import 'dart:async';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'panes.dart';
import 'poster_grid.dart';

/// Marge de chaque côté d'une rangée.
const rowSide = EdgeInsets.symmetric(horizontal: 24);

/// Écran fait de rangées. Haut et bas passent à la rangée voisine : laissé à
/// lui-même, Flutter saute par-dessus une rangée trop courte pour se trouver en
/// face. Passé la dernière rangée, on fait défiler ce qui reste.
class RowScreen extends StatelessWidget {
  const RowScreen({super.key, required this.child});

  final Widget child;

  static KeyEventResult _onKey(FocusNode screen, KeyEvent event) {
    final down = event.logicalKey == LogicalKeyboardKey.arrowDown;
    final up = event.logicalKey == LogicalKeyboardKey.arrowUp;
    final focus = FocusManager.instance.primaryFocus;
    final from = focus?.rect;
    if (event is KeyUpEvent || !(down || up) || from == null) {
      return KeyEventResult.ignored;
    }
    double gap(FocusNode n) =>
        down ? n.rect.top - from.bottom : from.top - n.rect.bottom;
    double aside(FocusNode n) => (n.rect.center.dx - from.center.dx).abs();
    final beyond = screen.traversalDescendants.where((n) => gap(n) >= 0);
    if (beyond.isEmpty) {
      _scroll(focus!.context, down ? 220 : -220);
      return KeyEventResult.handled;
    }
    final nearest = beyond.map(gap).reduce(min);
    final next = beyond
        .where((n) => gap(n) < nearest + 20)
        .reduce((a, b) => aside(b) < aside(a) ? b : a);
    FocusTraversalPolicy.defaultTraversalRequestFocusCallback(
      next,
      alignmentPolicy: down
          ? ScrollPositionAlignmentPolicy.keepVisibleAtEnd
          : ScrollPositionAlignmentPolicy.keepVisibleAtStart,
    );
    return KeyEventResult.handled;
  }

  static void _scroll(BuildContext? context, double by) {
    if (context == null) return;
    final position = Scrollable.maybeOf(context, axis: Axis.vertical)?.position;
    if (position == null) return;
    unawaited(
      position.animateTo(
        (position.pixels + by).clamp(
          position.minScrollExtent,
          position.maxScrollExtent,
        ),
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOut,
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Focus(
    canRequestFocus: false,
    skipTraversal: true,
    onKeyEvent: _onKey,
    child: child,
  );
}

/// Quand le focus entre dans [child], le garde en entier à l'écran.
class Reveal extends StatelessWidget {
  const Reveal({
    super.key,
    required this.child,
    this.alignment = 0.4,
    this.onKeyEvent,
    this.onEnter,
  });

  final Widget child;
  final double alignment;
  final FocusOnKeyEventCallback? onKeyEvent;
  final VoidCallback? onEnter;

  @override
  Widget build(BuildContext context) => Focus(
    canRequestFocus: false,
    skipTraversal: true,
    onKeyEvent: onKeyEvent,
    onFocusChange: (focused) {
      if (!focused) return;
      onEnter?.call();
      // Après le défilement que fait déjà Flutter.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!context.mounted) return;
        unawaited(
          Scrollable.ensureVisible(
            context,
            alignment: alignment,
            duration: const Duration(milliseconds: 200),
          ),
        );
      });
    },
    child: child,
  );
}

/// Un titre et une rangée. Le focus garde la rangée entière à l'écran, titre
/// compris.
class LabeledRow extends StatelessWidget {
  const LabeledRow({
    super.key,
    required this.title,
    required this.height,
    required this.child,
  });

  /// Nul quand un grand titre juste au-dessus le dit déjà.
  final String? title;
  final double height;
  final Widget child;

  /// Au bout de la rangée, on y reste : sans cela, le focus sauterait dans une
  /// autre.
  static KeyEventResult stay(FocusNode row, KeyEvent event) {
    final right = event.logicalKey == LogicalKeyboardKey.arrowRight;
    final left = event.logicalKey == LogicalKeyboardKey.arrowLeft;
    final at = FocusManager.instance.primaryFocus?.rect.center.dx;
    if (event is KeyUpEvent || !(left || right) || at == null) {
      return KeyEventResult.ignored;
    }
    final more = row.traversalDescendants.any(
      (n) => right ? n.rect.center.dx > at + 1 : n.rect.center.dx < at - 1,
    );
    return more ? KeyEventResult.ignored : KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) => Reveal(
    onKeyEvent: stay,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (title case final title?)
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 14, 24, 8),
            child: Row(
              spacing: 10,
              children: [
                // La couleur de la section.
                Container(
                  width: 4,
                  height: 18,
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.primary,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                Expanded(
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
              ],
            ),
          )
        else
          const SizedBox(height: 12),
        SizedBox(height: height, child: child),
      ],
    ),
  );
}

/// Une rangée d'affiches.
class PosterRow extends StatelessWidget {
  const PosterRow({
    super.key,
    required this.title,
    required this.posters,
    this.opened,
  });

  final String? title;

  /// Chaque affiche avec ce qui la distingue des autres.
  final List<(String, Poster)> posters;

  /// Où mène la flèche gauche, au bout de la rangée.
  final FocusNode? opened;

  @override
  Widget build(BuildContext context) => LabeledRow(
    title: title,
    height: PosterTile.size.height,
    child: ListView.separated(
      scrollDirection: Axis.horizontal,
      padding: rowSide,
      itemCount: posters.length,
      separatorBuilder: (_, _) => const SizedBox(width: 14),
      itemBuilder: (_, i) => SizedBox(
        key: ValueKey(posters[i].$1),
        width: PosterTile.size.width,
        child: BackToOpened(
          opened: i == 0 ? opened : null,
          child: PosterTile(posters[i].$2),
        ),
      ),
    ),
  );
}
