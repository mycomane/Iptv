import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

extension ConfirmKey on LogicalKeyboardKey {
  /// La touche OK d'une manette ou d'un clavier.
  bool get isConfirm =>
      this == LogicalKeyboardKey.select ||
      this == LogicalKeyboardKey.enter ||
      this == LogicalKeyboardKey.numpadEnter ||
      this == LogicalKeyboardKey.gameButtonA;
}

/// Ligne cliquable dont le focus se voit de l'autre bout du salon.
class FocusTile extends StatefulWidget {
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
  State<FocusTile> createState() => _FocusTileState();
}

class _FocusTileState extends State<FocusTile> {
  bool _focused = false;

  /// OK est enfoncé sur cette ligne, et l'appui long n'a pas encore servi.
  bool _pressing = false;

  /// Flutter clique dès que OK descend : trop tôt pour distinguer un appui
  /// long. On attend donc que la touche remonte ou se répète.
  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (widget.onLongPress == null || !event.logicalKey.isConfirm) {
      return KeyEventResult.ignored;
    }
    switch (event) {
      case KeyDownEvent():
        _pressing = true;
      case KeyRepeatEvent() when _pressing:
        _pressing = false;
        widget.onLongPress!();
      case KeyUpEvent() when _pressing:
        _pressing = false;
        widget.onPressed();
      default:
    }
    return KeyEventResult.handled;
  }

  void _onFocusChange(bool focused) {
    _pressing = false;
    setState(() => _focused = focused);
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData(colorScheme: colors, textTheme: texts) = Theme.of(context);
    final foreground = _focused ? colors.surface : colors.onSurface;
    Widget tinted(Widget child) => IconTheme.merge(
      data: IconThemeData(color: foreground),
      child: child,
    );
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
        child: Focus(
          canRequestFocus: false,
          skipTraversal: true,
          onKeyEvent: _onKey,
          child: InkWell(
            focusNode: widget.focusNode,
            autofocus: widget.autofocus,
            focusColor: Colors.transparent,
            onFocusChange: _onFocusChange,
            onTap: widget.onPressed,
            onLongPress: widget.onLongPress,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(
                spacing: 14,
                children: [
                  if (widget.leading case final leading?) tinted(leading),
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
                            maxLines: widget.subtitleLines,
                          ),
                      ],
                    ),
                  ),
                  if (widget.trailing case final trailing?) tinted(trailing),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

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
