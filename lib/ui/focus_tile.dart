import 'package:material_ui/material_ui.dart';

import 'pressable.dart';

/// Ligne cliquable dont le focus se voit de l'autre bout du salon.
class FocusTile extends StatelessWidget {
  const FocusTile({
    super.key,
    required this.label,
    required this.onPressed,
    this.onLongPress,
    this.subtitle,
    this.subtitleLines = 1,
    this.leading,
    this.trailing,
    this.focusNode,
    this.selected = false,
    this.autofocus = false,
  });

  final String label;
  final String? subtitle;
  final int subtitleLines;
  final VoidCallback onPressed;

  /// Doigt maintenu, ou touche OK maintenue à la manette.
  final VoidCallback? onLongPress;
  final Widget? leading;
  final Widget? trailing;
  final FocusNode? focusNode;
  final bool selected;
  final bool autofocus;

  @override
  Widget build(BuildContext context) => Pressable(
    onPressed: onPressed,
    onLongPress: onLongPress,
    focusNode: focusNode,
    autofocus: autofocus,
    builder: (context, focused) {
      final ThemeData(colorScheme: colors, textTheme: texts) = Theme.of(
        context,
      );
      final foreground = focused ? colors.surface : colors.onSurface;
      Widget tinted(Widget child) => IconTheme.merge(
        data: IconThemeData(color: foreground),
        child: child,
      );
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: focused
                ? colors.onSurface
                : selected
                ? colors.primaryContainer
                : colors.surfaceContainer,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              spacing: 14,
              children: [
                if (leading case final leading?) tinted(leading),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _line(label, texts.titleMedium, foreground),
                      if (subtitle case final subtitle?)
                        _line(
                          subtitle,
                          texts.bodySmall,
                          foreground.withValues(alpha: 0.7),
                          maxLines: subtitleLines,
                        ),
                    ],
                  ),
                ),
                if (trailing case final trailing?) tinted(trailing),
              ],
            ),
          ),
        ),
      );
    },
  );

  static Widget _line(
    String text,
    TextStyle? style,
    Color color, {
    int maxLines = 1,
  }) => Text(
    text,
    maxLines: maxLines,
    overflow: TextOverflow.ellipsis,
    style: style?.copyWith(color: color),
  );
}
