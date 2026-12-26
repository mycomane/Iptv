import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../catalog/catalog.dart';
import '../catalog/channel_name.dart';
import '../favorites/favorites.dart';
import '../xtream/client.dart';
import '../xtream/models.dart';
import 'channel_tile.dart';
import 'focus_tile.dart';
import 'pressable.dart';
import 'search_screen.dart';

/// Les favoris, dans l'ordre choisi. Un clic joue la chaîne; un appui long ouvre
/// le menu pour la déplacer ou la retirer.
class FavoritesList extends StatelessWidget {
  const FavoritesList({
    super.key,
    required this.favorites,
    required this.catalog,
    required this.client,
    this.autofocus = false,
  });

  final Favorites favorites;
  final Catalog catalog;
  final XtreamClient client;
  final bool autofocus;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: favorites,
    builder: (context, _) {
      if (!favorites.ready) return const SizedBox.shrink();
      final items = favorites.items;
      if (items.isEmpty) {
        return const Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Text(
              'Aucun favori. Maintiens OK sur une chaîne pour l’ajouter ici.',
              textAlign: TextAlign.center,
            ),
          ),
        );
      }
      return ListView.builder(
        itemCount: items.length,
        itemBuilder: (_, i) => _tile(context, items[i], i),
      );
    },
  );

  Widget _tile(BuildContext context, Favorite favorite, int index) => FocusTile(
    key: ValueKey(favorite.id),
    label: favorite.channel.name,
    subtitle: switch (favorite.state) {
      FavoriteState.ready => favorite.category,
      FavoriteState.waiting => 'En attente de la nouvelle liste…',
      FavoriteState.lost => 'Introuvable. OK pour choisir la remplaçante.',
    },
    leading: ChannelLogo(favorite.channel.logo),
    trailing: favorite.state == FavoriteState.lost
        ? const Icon(Icons.link_off)
        : null,
    autofocus: autofocus && index == 0,
    onPressed: () {
      switch (favorite.state) {
        case FavoriteState.ready:
          playChannel(context, favorite.channel, client, catalog, favorites);
        case FavoriteState.lost:
          unawaited(_pick(context, favorite));
        case FavoriteState.waiting:
      }
    },
    onLongPress: () => unawaited(_menu(context, favorite, index)),
  );

  Future<void> _pick(BuildContext context, Favorite favorite) async {
    final channel = await Navigator.of(context).push(
      MaterialPageRoute<LiveChannel>(
        builder: (_) => ChannelSearchScreen(
          catalog: catalog,
          client: client,
          favorites: favorites,
          replacing: ChannelName.parse(favorite.channel.name).base,
        ),
      ),
    );
    if (channel != null) await favorites.replace(favorite, channel);
  }

  Future<void> _menu(BuildContext context, Favorite favorite, int index) async {
    final last = favorites.items.length - 1;
    final action = await showDialog<Future<void> Function()>(
      context: context,
      builder: (context) {
        Widget option(
          String label,
          Future<void> Function() action, {
          bool first = false,
        }) => FocusTile(
          label: label,
          autofocus: first,
          onPressed: () => Navigator.of(context).pop(action),
        );
        return SimpleDialog(
          title: Text(favorite.channel.name),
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
                  if (index > 0) ...[
                    option(
                      'Mettre en premier',
                      () => favorites.move(favorite, 0),
                      first: true,
                    ),
                    option('Monter', () => favorites.move(favorite, index - 1)),
                  ],
                  if (index < last)
                    option(
                      'Descendre',
                      () => favorites.move(favorite, index + 1),
                      first: index == 0,
                    ),
                  option(
                    'Retirer des favoris',
                    () => favorites.remove(favorite),
                    first: last == 0,
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
    await action?.call();
  }
}
