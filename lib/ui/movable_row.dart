import '../lang.dart';

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'card_menu.dart';
import 'touch.dart';

/// Ce qu'une carte de [MovableRow] doit faire de ses clics. [drop] n'est là que
/// pendant qu'on la déplace, et remplace alors son clic habituel.
typedef MovableCard = ({VoidCallback? drop, VoidCallback onLongPress});

/// Une rangée dans l'ordre choisi par l'usager. Un appui long offre de déplacer
/// la carte ou de la retirer. Déplacée, elle suit la manette : OK la pose,
/// Retour la remet à sa place.
class MovableRow extends StatefulWidget {
  const MovableRow({
    super.key,
    required this.ids,
    required this.width,
    required this.gap,
    required this.padding,
    required this.nameOf,
    required this.removeLabel,
    required this.card,
    required this.onMove,
    required this.onRemove,
  });

  /// Ce qui distingue chaque carte, dans l'ordre.
  final List<Object> ids;
  final double width;
  final double gap;
  final EdgeInsets padding;

  /// Les index ci-dessous sont ceux de [ids].
  final String Function(int index) nameOf;
  final String removeLabel;
  final Widget Function(int index, MovableCard actions) card;
  final Future<void> Function(int from, int to) onMove;
  final Future<void> Function(int index) onRemove;

  @override
  State<MovableRow> createState() => _MovableRowState();
}

class _MovableRowState extends State<MovableRow> {
  final _scroll = ScrollController();

  /// La carte qu'on déplace.
  Object? _moving;

  /// L'ordre montré, tant que le vrai n'a pas suivi.
  List<Object>? _order;

  @override
  void didUpdateWidget(MovableRow old) {
    super.didUpdateWidget(old);
    final order = _order;
    if (order == null) return;
    final changed = !setEquals(order.toSet(), widget.ids.toSet());
    if (changed) _moving = null;
    if (changed || _moving == null && listEquals(order, widget.ids)) {
      _order = null;
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _menu(Object id) async {
    final index = widget.ids.indexOf(id);
    final action = await cardMenu(
      context,
      title: widget.nameOf(index),
      removeLabel: widget.removeLabel,
      canMove: widget.ids.length > 1,
    );
    if (!mounted) return;
    // La liste a pu changer pendant ce temps.
    final now = widget.ids.indexOf(id);
    if (now < 0) return;
    switch (action) {
      case CardAction.move:
        setState(() {
          _moving = id;
          _order = [...widget.ids];
        });
        ScaffoldMessenger.of(context)
          ..clearSnackBars()
          ..showSnackBar(
            SnackBar(
              content: Text(
                touchOnly
                    ? tr(
                        'Touche les flèches, puis la carte pour la poser.',
                        'Tap the arrows, then the card to drop it.',
                      )
                    : tr(
                        'Gauche ou droite pour déplacer, OK pour poser.',
                        'Left or right to move, OK to drop.',
                      ),
              ),
            ),
          );
      case CardAction.remove:
        await widget.onRemove(now);
      case null:
    }
  }

  void _step(int by) {
    final (order, id) = (_order, _moving);
    if (order == null || id == null) return;
    final from = order.indexOf(id);
    final to = from + by;
    if (to < 0 || to >= order.length) return;
    setState(
      () => _order = [...order]
        ..removeAt(from)
        ..insert(to, id),
    );
    final position = _scroll.position;
    final middle =
        widget.padding.left +
        to * (widget.width + widget.gap) +
        widget.width / 2;
    unawaited(
      _scroll.animateTo(
        (middle - position.viewportDimension / 2).clamp(
          position.minScrollExtent,
          position.maxScrollExtent,
        ),
        duration: const Duration(milliseconds: 150),
        curve: Curves.easeOut,
      ),
    );
  }

  void _drop() {
    final (order, id) = (_order, _moving);
    if (order == null || id == null) return;
    final (from, to) = (widget.ids.indexOf(id), order.indexOf(id));
    ScaffoldMessenger.of(context).clearSnackBars();
    setState(() {
      _moving = null;
      if (from == to) _order = null;
    });
    if (from != to) unawaited(widget.onMove(from, to));
  }

  void _cancel() {
    ScaffoldMessenger.of(context).clearSnackBars();
    setState(() {
      _moving = null;
      _order = null;
    });
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    final by = switch (event.logicalKey) {
      LogicalKeyboardKey.arrowLeft => -1,
      LogicalKeyboardKey.arrowRight => 1,
      LogicalKeyboardKey.arrowUp || LogicalKeyboardKey.arrowDown => 0,
      _ => null,
    };
    if (_moving == null || by == null) return KeyEventResult.ignored;
    if (event is! KeyUpEvent) _step(by);
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final order = _order ?? widget.ids;
    return PopScope(
      canPop: _moving == null,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) _cancel();
      },
      child: Focus(
        canRequestFocus: false,
        skipTraversal: true,
        onKeyEvent: _onKey,
        child: ListView.separated(
          controller: _scroll,
          scrollDirection: Axis.horizontal,
          padding: widget.padding,
          itemCount: order.length,
          separatorBuilder: (_, _) => SizedBox(width: widget.gap),
          findItemIndexCallback: (key) {
            final index = order.indexOf((key as ValueKey<Object>).value);
            return index < 0 ? null : index;
          },
          itemBuilder: (_, i) {
            final id = order[i];
            final moving = id == _moving;
            return SizedBox(
              key: ValueKey<Object>(id),
              width: widget.width,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  widget.card(widget.ids.indexOf(id), (
                    // Une autre carte touchée pose aussi celle qu'on tient.
                    drop: _moving == null ? null : _drop,
                    onLongPress: () =>
                        _moving == null ? unawaited(_menu(id)) : _drop(),
                  )),
                  if (moving) ...[
                    if (i > 0) _arrow(-1),
                    if (i < order.length - 1) _arrow(1),
                  ],
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _arrow(int by) {
    final colors = Theme.of(context).colorScheme;
    return Align(
      alignment: Alignment(by.toDouble(), 0),
      child: ExcludeFocus(
        child: GestureDetector(
          onTap: () => _step(by),
          child: Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: colors.primary,
              shape: BoxShape.circle,
            ),
            child: Icon(
              by < 0 ? Icons.chevron_left : Icons.chevron_right,
              size: 32,
              color: colors.onPrimary,
            ),
          ),
        ),
      ),
    );
  }
}
