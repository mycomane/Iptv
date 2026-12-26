import 'package:material_ui/material_ui.dart';

/// Ligne cliquable dont le focus se voit de l'autre bout du salon.
class FocusTile extends StatefulWidget {
  const FocusTile({
    super.key,
    required this.label,
    required this.onPressed,
    this.subtitle,
    this.leading,
    this.selected = false,
    this.autofocus = false,
  });

  final String label;
  final String? subtitle;
  final VoidCallback onPressed;
  final Widget? leading;
  final bool selected;
  final bool autofocus;

  @override
  State<FocusTile> createState() => _FocusTileState();
}

class _FocusTileState extends State<FocusTile> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final ThemeData(colorScheme: colors, textTheme: texts) = Theme.of(context);
    final foreground = _focused ? colors.surface : colors.onSurface;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
      child: Material(
        color: _focused
            ? colors.onSurface
            : widget.selected
            ? colors.primaryContainer
            : colors.surfaceContainer,
        borderRadius: BorderRadius.circular(10),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          autofocus: widget.autofocus,
          focusColor: Colors.transparent,
          onFocusChange: (focused) => setState(() => _focused = focused),
          onTap: widget.onPressed,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              children: [
                if (widget.leading case final leading?) ...[
                  IconTheme.merge(
                    data: IconThemeData(color: foreground),
                    child: leading,
                  ),
                  const SizedBox(width: 14),
                ],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _line(widget.label, texts.titleMedium, foreground),
                      if (widget.subtitle case final subtitle?)
                        _line(
                          subtitle,
                          texts.bodySmall,
                          foreground.withValues(alpha: 0.7),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  static Widget _line(String text, TextStyle? style, Color color) => Text(
    text,
    maxLines: 1,
    overflow: TextOverflow.ellipsis,
    style: style?.copyWith(color: color),
  );
}
