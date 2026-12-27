import 'package:material_ui/material_ui.dart';

import 'touch.dart';

/// Bouton du lecteur : un pictogramme. À la manette, celui où l'on est devient
/// blanc et dit son nom; au doigt, un appui long le dit.
class PlayerButton extends StatefulWidget {
  const PlayerButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onPressed,
    this.focusNode,
    this.main = false,
    this.named = true,
  });

  final IconData icon;
  final String label;
  final VoidCallback onPressed;
  final FocusNode? focusNode;

  /// Lecture et pause : plus gros que les autres.
  final bool main;

  /// Faux quand le pictogramme dit déjà tout.
  final bool named;

  @override
  State<PlayerButton> createState() => _PlayerButtonState();
}

class _PlayerButtonState extends State<PlayerButton> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final lit = _focused && !touchOnly;
    final size = widget.main ? 52.0 : 44.0;
    final ink = lit ? Colors.black : Colors.white;
    return Tooltip(
      message: widget.label,
      child: Material(
        color: lit
            ? Colors.white
            : widget.main
            ? Colors.white24
            : Colors.transparent,
        shape: const StadiumBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          focusNode: widget.focusNode,
          focusColor: Colors.transparent,
          onFocusChange: (focused) => setState(() => _focused = focused),
          onTap: widget.onPressed,
          child: AnimatedSize(
            duration: const Duration(milliseconds: 120),
            alignment: Alignment.centerLeft,
            child: SizedBox(
              height: size,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    width: size,
                    child: Icon(
                      widget.icon,
                      size: widget.main ? 34 : 26,
                      color: ink,
                    ),
                  ),
                  if (lit && widget.named)
                    Padding(
                      padding: const EdgeInsets.only(right: 16),
                      child: ExcludeSemantics(
                        child: Text(
                          widget.label,
                          style: Theme.of(context).textTheme.labelLarge
                              ?.copyWith(color: ink),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
