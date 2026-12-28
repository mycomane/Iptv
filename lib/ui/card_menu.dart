import '../lang.dart';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'focus_tile.dart';
import 'pressable.dart';

enum CardAction { move, remove }

/// Menu d'un appui long. Rien ne se retire sans être passé par ici : le choix
/// de départ n'est jamais « Retirer ».
Future<CardAction?> cardMenu(
  BuildContext context, {
  required String title,
  required String removeLabel,
  bool canMove = false,
}) => showDialog<CardAction>(
  context: context,
  builder: (context) {
    Widget option(
      IconData icon,
      String label,
      CardAction? action, {
      bool first = false,
    }) => FocusTile(
      leading: Icon(icon),
      label: label,
      autofocus: first,
      onPressed: () => Navigator.of(context).pop(action),
    );
    return SimpleDialog(
      title: Text(title),
      children: [
        // OK est encore enfoncé quand le menu s'ouvre : ses répétitions ne
        // doivent rien choisir.
        Focus(
          canRequestFocus: false,
          skipTraversal: true,
          onKeyEvent: (_, event) =>
              event is KeyRepeatEvent && event.logicalKey.isConfirm
              ? KeyEventResult.handled
              : KeyEventResult.ignored,
          child: Column(
            children: [
              if (canMove)
                option(
                  Icons.swap_horiz,
                  tr('Déplacer', 'Move'),
                  CardAction.move,
                  first: true,
                ),
              option(Icons.delete_outline, removeLabel, CardAction.remove),
              option(
                Icons.close,
                tr('Annuler', 'Cancel'),
                null,
                first: !canMove,
              ),
            ],
          ),
        ),
      ],
    );
  },
);
