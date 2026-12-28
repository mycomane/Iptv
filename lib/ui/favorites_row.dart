import '../lang.dart';

import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../catalog/catalog.dart';
import '../catalog/channel_name.dart';
import '../favorites/favorites.dart';
import '../favorites/now_playing.dart';
import '../xtream/client.dart';
import '../xtream/models.dart';
import 'channel_tile.dart';
import 'movable_row.dart';
import 'pressable.dart';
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
  });

  static const height = 128.0;
  static const _width = 172.0;

  final Favorites favorites;
  final NowPlaying nowPlaying;
  final Catalog catalog;
  final XtreamClient client;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([favorites, nowPlaying]),
    builder: (context, _) {
      final items = favorites.items;
      return MovableRow(
        ids: [for (final f in items) f.id],
        width: _width,
        gap: 12,
        padding: padding,
        nameOf: (i) => items[i].channel.name,
        removeLabel: tr('Retirer de Ma liste', 'Remove from My List'),
        card: (i, actions) => _card(context, items[i], i, actions),
        onMove: (from, to) => favorites.move(items[from], to),
        onRemove: (i) => favorites.remove(items[i]),
      );
    },
  );

  Widget _card(
    BuildContext context,
    Favorite favorite,
    int index,
    MovableCard actions,
  ) => Pressable(
    autofocus: index == 0,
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
    builder: (context, focused) {
      final ThemeData(colorScheme: colors, textTheme: texts) = Theme.of(
        context,
      );
      final foreground = focused ? colors.surface : colors.onSurface;
      final now = switch (favorite.state) {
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
      };
      return Container(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 10),
        decoration: BoxDecoration(
          color: focused ? colors.onSurface : colors.surfaceContainer,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Column(
          children: [
            Expanded(
              child: IconTheme.merge(
                data: IconThemeData(color: foreground),
                child: ChannelLogo(favorite.channel.logo, large: true),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              favorite.channel.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: texts.titleSmall?.copyWith(color: foreground),
            ),
            Text(
              now ?? '',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: texts.bodySmall?.copyWith(
                color: foreground.withValues(alpha: 0.7),
              ),
            ),
          ],
        ),
      );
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
