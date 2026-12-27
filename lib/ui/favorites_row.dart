import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../catalog/catalog.dart';
import '../catalog/channel_name.dart';
import '../favorites/favorites.dart';
import '../favorites/now_playing.dart';
import '../xtream/client.dart';
import '../xtream/models.dart';
import 'channel_tile.dart';
import 'focus_tile.dart';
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
    builder: (context, _) => ListView.separated(
      scrollDirection: Axis.horizontal,
      padding: padding,
      itemCount: favorites.items.length,
      separatorBuilder: (_, _) => const SizedBox(width: 12),
      itemBuilder: (_, i) => SizedBox(
        key: ValueKey(favorites.items[i].id),
        width: _width,
        child: _card(context, favorites.items[i], i),
      ),
      findItemIndexCallback: (key) {
        final id = (key as ValueKey<int>).value;
        final index = favorites.items.indexWhere((f) => f.id == id);
        return index < 0 ? null : index;
      },
    ),
  );

  Widget _card(BuildContext context, Favorite favorite, int index) => Pressable(
    autofocus: index == 0,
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
    builder: (context, focused) {
      final ThemeData(colorScheme: colors, textTheme: texts) = Theme.of(
        context,
      );
      final foreground = focused ? colors.surface : colors.onSurface;
      final now = switch (favorite.state) {
        FavoriteState.ready => nowPlaying.of(favorite.channel.streamId),
        FavoriteState.waiting => 'En attente de la liste…',
        FavoriteState.lost =>
          touchOnly
              ? 'Introuvable. Touche pour choisir.'
              : 'Introuvable. OK pour choisir.',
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
                    option(
                      'Vers la gauche',
                      () => favorites.move(favorite, index - 1),
                    ),
                  ],
                  if (index < last)
                    option(
                      'Vers la droite',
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
