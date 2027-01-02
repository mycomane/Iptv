import '../lang.dart';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'section.dart';
import 'touch.dart';

/// Un choix à gauche, son contenu à droite : côte à côte sur la télé, l'un
/// après l'autre sur l'iPhone.
class SplitView extends StatelessWidget {
  const SplitView({
    super.key,
    required this.left,
    required this.right,
    required this.placeholder,
    required this.onClose,
    this.leaveFromRight = false,
  });

  final Widget left;

  /// Contenu ouvert, ou `null`. Reçoit de quoi le fermer sur l'iPhone.
  final Widget Function(VoidCallback? onBack)? right;
  final String placeholder;
  final VoidCallback onClose;

  /// Sur la télé, « Retour » quitte l'écran au lieu de fermer le contenu.
  final bool leaveFromRight;

  static const _wide = 700.0;

  static bool isWide(BuildContext context) =>
      MediaQuery.sizeOf(context).width >= _wide;

  @override
  Widget build(BuildContext context) {
    final wide = isWide(context);
    final right = this.right;
    return PopScope(
      canPop: right == null || (wide && leaveFromRight),
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) onClose();
      },
      child: Scaffold(
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.only(top: 16),
            child: wide
                ? Row(
                    children: [
                      SizedBox(width: 340, child: left),
                      Expanded(
                        child: right == null
                            ? Center(child: Text(placeholder))
                            : right(null),
                      ),
                    ],
                  )
                : right == null
                ? left
                : right(onClose),
          ),
        ),
      ),
    );
  }
}

/// Flèche gauche : ramène à la ligne [opened], plutôt qu'à celle qui se trouve
/// en face.
class BackToOpened extends StatelessWidget {
  const BackToOpened({super.key, required this.opened, required this.child});

  final FocusNode? opened;
  final Widget child;

  @override
  Widget build(BuildContext context) => Focus(
    canRequestFocus: false,
    skipTraversal: true,
    onKeyEvent: (_, event) {
      final opened = this.opened;
      if (event is KeyUpEvent ||
          event.logicalKey != LogicalKeyboardKey.arrowLeft ||
          opened?.context == null) {
        return KeyEventResult.ignored;
      }
      opened!.requestFocus();
      return KeyEventResult.handled;
    },
    child: child,
  );
}

/// Retrouve sa place quand la liste revient à l'écran.
class KeptScroll extends ScrollController {
  double _last = 0;

  @override
  double get initialScrollOffset => _last;

  @override
  void detach(ScrollPosition position) {
    if (position.hasPixels) _last = position.pixels;
    super.detach(position);
  }
}

/// Bouton rond d'un en-tête, au focus bien visible.
class HeaderAction extends StatelessWidget {
  const HeaderAction(this.icon, this.label, this.onPressed, {super.key});

  final IconData icon;
  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: label,
    onPressed: onPressed,
    icon: Icon(icon),
    style: ButtonStyle(
      side: WidgetStateProperty.resolveWith(
        (states) => states.highlighted
            ? BorderSide(
                color: Theme.of(context).colorScheme.onSurface,
                width: 3,
              )
            : null,
      ),
    ),
  );
}

/// Rien à montrer encore : première ouverture, ou premier essai manqué.
class FirstLoad extends StatelessWidget {
  const FirstLoad({
    super.key,
    required this.message,
    required this.error,
    required this.onRetry,
  });

  final String message;
  final String? error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        spacing: 16,
        children: [
          if (error == null) const CircularProgressIndicator(),
          Text(error ?? message, textAlign: TextAlign.center),
          if (error != null)
            FilledButton(
              autofocus: true,
              onPressed: onRetry,
              child: Text(tr('Réessayer', 'Try again')),
            ),
        ],
      ),
    ),
  );
}

/// « 20 002 », avec une espace insécable.
String grouped(int count) =>
    '$count'.replaceAllMapped(RegExp(r'\B(?=(\d{3})+$)'), (_) => '\u00A0');

/// « à jour », « il y a 3 h ».
String ageOf(DateTime last) {
  final age = DateTime.now().difference(last);
  return switch (age) {
    _ when age.inMinutes < 1 => tr('à jour', 'up to date'),
    _ when age.inHours < 1 => tr(
      'il y a ${age.inMinutes} min',
      '${age.inMinutes} min ago',
    ),
    _ when age.inDays < 1 => tr(
      'il y a ${age.inHours} h',
      '${age.inHours} h ago',
    ),
    _ => tr('il y a ${age.inDays} j', '${age.inDays} d ago'),
  };
}

class Pane extends StatelessWidget {
  const Pane({
    super.key,
    required this.title,
    required this.body,
    this.status,
    this.section,
    this.leading,
    this.footer,
    this.actions = const [],
  });

  final String title;
  final Widget body;
  final String? status;

  /// Met le pictogramme de la section devant le titre.
  final Section? section;
  final Widget? leading;

  /// Petite ligne toujours visible, tout en bas.
  final String? footer;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final texts = Theme.of(context).textTheme;
    return FocusTraversalGroup(
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 12, 8),
            child: Row(
              children: [
                ?leading,
                if (section case final section?)
                  Padding(
                    padding: const EdgeInsets.only(right: 12),
                    child: Icon(section.icon, size: 32, color: section.color),
                  ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: texts.headlineSmall,
                      ),
                      if (status case final status?)
                        Text(status, maxLines: 2, style: texts.bodySmall),
                    ],
                  ),
                ),
                ...actions,
              ],
            ),
          ),
          Expanded(child: body),
          if (footer case final footer?)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
              child: Text(footer, style: texts.bodySmall),
            ),
        ],
      ),
    );
  }
}
