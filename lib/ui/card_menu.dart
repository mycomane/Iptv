import '../lang.dart';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'focus_tile.dart';
import 'pressable.dart';

enum CardAction { move, remove }

enum EpisodeAction { seen, unseen }

typedef _Option<T> = ({IconData icon, String label, String? note, T? action});

/// Menu d'un appui long. Rien ne se retire sans être passé par ici : le choix
/// de départ n'est jamais « Retirer ».
Future<CardAction?> cardMenu(
  BuildContext context, {
  required String title,
  required String removeLabel,
  bool canMove = false,
}) => _menu(context, title, first: canMove ? 0 : 1, [
  if (canMove)
    (
      icon: Icons.swap_horiz,
      label: tr('Déplacer', 'Move'),
      note: null,
      action: CardAction.move,
    ),
  (
    icon: Icons.delete_outline,
    label: removeLabel,
    note: null,
    action: CardAction.remove,
  ),
]);

/// Dire où l'on est rendu dans une série, sans l'avoir regardée ici.
Future<EpisodeAction?> episodeMenu(
  BuildContext context, {
  required String title,
  required bool seen,
}) => _menu(context, title, first: 0, [
  seen
      ? (
          icon: Icons.remove_done,
          label: tr('Marquer comme non vu', 'Mark as unwatched'),
          note: tr('Les épisodes d’après aussi.', 'Later episodes too.'),
          action: EpisodeAction.unseen,
        )
      : (
          icon: Icons.done_all,
          label: tr('Marquer comme vu', 'Mark as watched'),
          note: tr('Les épisodes d’avant aussi.', 'Earlier episodes too.'),
          action: EpisodeAction.seen,
        ),
]);

/// [first] : le choix de départ. « Annuler » vient toujours en dernier.
Future<T?> _menu<T>(
  BuildContext context,
  String title,
  List<_Option<T>> options, {
  required int first,
}) => showDialog<T>(
  context: context,
  builder: (context) => SimpleDialog(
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
            for (final (i, option) in [
              ...options,
              (
                icon: Icons.close,
                label: tr('Annuler', 'Cancel'),
                note: null,
                action: null,
              ),
            ].indexed)
              FocusTile(
                leading: Icon(option.icon),
                label: option.label,
                subtitle: option.note,
                autofocus: i == first,
                onPressed: () => Navigator.of(context).pop(option.action),
              ),
          ],
        ),
      ),
    ],
  ),
);
