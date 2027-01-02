import '../lang.dart';

import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../catalog/catalog.dart';
import '../catalog/channel_name.dart';
import '../favorites/favorites.dart';
import '../favorites/now_playing.dart';
import '../xtream/client.dart';
import '../xtream/models.dart';
import 'channel_card.dart';
import 'channel_tile.dart';
import 'movable_row.dart';
import 'panes.dart';
import 'search_screen.dart';
import 'touch.dart';

/// Les favoris en rangée, dans l'ordre choisi. Un clic joue la chaîne; un appui
/// long ouvre le menu pour la déplacer ou la retirer.
class FavoritesRow extends StatelessWidget {
  const FavoritesRow({
    super.key,
    required this.favorites,
    required this.nowPlaying,
    required this.catalog,
    required this.client,
    required this.padding,
    this.opened,
  });

  final Favorites favorites;
  final NowPlaying nowPlaying;
  final Catalog catalog;
  final XtreamClient client;
  final EdgeInsets padding;

  /// Où mène la flèche gauche, au bout de la rangée.
  final FocusNode? opened;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([favorites, nowPlaying]),
    builder: (context, _) {
      final items = favorites.items;
      return MovableRow(
        ids: [for (final f in items) f.id],
        width: ChannelCard.size.width,
        gap: 12,
        padding: padding,
        nameOf: (i) => items[i].channel.name,
        removeLabel: tr('Retirer de Ma liste', 'Remove from My List'),
        card: (i, actions) => BackToOpened(
          // Une carte qu'on déplace garde les flèches pour elle.
          opened: i == 0 && actions.drop == null ? opened : null,
          child: _card(context, items[i], actions),
        ),
        onMove: (from, to) => favorites.move(items[from], to),
        onRemove: (i) => favorites.remove(items[i]),
      );
    },
  );

  Widget _card(BuildContext context, Favorite favorite, MovableCard actions) =>
      ChannelCard(
        onPressed:
            actions.drop ??
            () {
              switch (favorite.state) {
                case FavoriteState.ready:
                  playChannel(
                    context,
                    favorite.channel,
                    client,
                    catalog,
                    favorites,
                  );
                case FavoriteState.lost:
                  unawaited(_pick(context, favorite));
                case FavoriteState.waiting:
              }
            },
        onLongPress: actions.onLongPress,
        name: favorite.channel.name,
        logo: favorite.channel.logo,
        note: switch (favorite.state) {
          FavoriteState.ready => nowPlaying.of(favorite.channel.streamId),
          FavoriteState.waiting => tr(
            'En attente de la liste…',
            'Waiting for the list…',
          ),
          FavoriteState.lost =>
            touchOnly
                ? tr(
                    'Introuvable. Touche pour choisir.',
                    'Not found. Tap to choose.',
                  )
                : tr(
                    'Introuvable. OK pour choisir.',
                    'Not found. Press OK to choose.',
                  ),
        },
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
}
