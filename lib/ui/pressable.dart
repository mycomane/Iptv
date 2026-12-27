import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'touch.dart';

extension ConfirmKey on LogicalKeyboardKey {
  /// La touche OK d'une manette ou d'un clavier.
  bool get isConfirm =>
      this == LogicalKeyboardKey.select ||
      this == LogicalKeyboardKey.enter ||
      this == LogicalKeyboardKey.numpadEnter ||
      this == LogicalKeyboardKey.gameButtonA;
}

/// Zone cliquable au doigt et à la manette, avec appui long sur les deux.
class Pressable extends StatefulWidget {
  const Pressable({
    super.key,
    required this.onPressed,
    required this.builder,
    this.onLongPress,
    this.focusNode,
    this.autofocus = false,
  });

  final VoidCallback onPressed;

  /// Doigt maintenu, ou touche OK maintenue à la manette.
  final VoidCallback? onLongPress;
  final Widget Function(BuildContext context, bool focused) builder;
  final FocusNode? focusNode;
  final bool autofocus;

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool _focused = false;

  /// OK est enfoncé ici, et l'appui long n'a pas encore servi.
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

  @override
  Widget build(BuildContext context) => Focus(
    canRequestFocus: false,
    skipTraversal: true,
    onKeyEvent: _onKey,
    child: Material(
      type: MaterialType.transparency,
      child: InkWell(
        focusNode: widget.focusNode,
        autofocus: widget.autofocus,
        focusColor: Colors.transparent,
        borderRadius: BorderRadius.circular(10),
        onFocusChange: (focused) {
          _pressing = false;
          setState(() => _focused = focused);
        },
        onTap: widget.onPressed,
        onLongPress: widget.onLongPress,
        child: widget.builder(context, _focused && !touchOnly),
      ),
    ),
  );
}
