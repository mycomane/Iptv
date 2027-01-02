import '../lang.dart';

import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../catalog/catalog.dart';
import '../favorites/channel_history.dart';
import '../favorites/favorites.dart';
import '../xtream/client.dart';
import '../xtream/models.dart';
import 'card_menu.dart';
import 'channel_tile.dart';
import 'panes.dart';
import 'pressable.dart';
import 'rows.dart';

/// Une chaîne en carte, pour les rangées : son logo, son nom et une note.
class ChannelCard extends StatelessWidget {
  const ChannelCard({
    super.key,
    required this.name,
    required this.logo,
    required this.note,
    required this.onPressed,
    required this.onLongPress,
  });

  static const size = Size(172, 128);

  final String name;
  final String? logo;
  final String? note;
  final VoidCallback onPressed;
  final VoidCallback onLongPress;

  @override
  Widget build(BuildContext context) => Pressable(
    onPressed: onPressed,
    onLongPress: onLongPress,
    builder: (context, focused) {
      final ThemeData(colorScheme: colors, textTheme: texts) = Theme.of(
        context,
      );
      final foreground = focused ? colors.surface : colors.onSurface;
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
                child: ChannelLogo(logo, large: true),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: texts.titleSmall?.copyWith(color: foreground),
            ),
            Text(
              note ?? '',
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
}

/// Des chaînes déjà regardées. Un clic joue, un appui long fait oublier.
class WatchedChannelsRow extends StatelessWidget {
  const WatchedChannelsRow({
    super.key,
    required this.title,
    required this.channels,
    required this.history,
    required this.catalog,
    required this.client,
    required this.favorites,
    this.opened,
  });

  final String? title;
  final List<({LiveChannel channel, String note})> channels;
  final ChannelHistory history;
  final Catalog catalog;
  final XtreamClient client;
  final Favorites favorites;

  /// Où mène la flèche gauche, au bout de la rangée.
  final FocusNode? opened;

  @override
  Widget build(BuildContext context) => LabeledRow(
    title: title,
    height: ChannelCard.size.height,
    child: ListView.separated(
      scrollDirection: Axis.horizontal,
      padding: rowSide,
      itemCount: channels.length,
      separatorBuilder: (_, _) => const SizedBox(width: 12),
      itemBuilder: (context, i) {
        final (:channel, :note) = channels[i];
        return SizedBox(
          key: ValueKey(channel.name),
          width: ChannelCard.size.width,
          child: BackToOpened(
            opened: i == 0 ? opened : null,
            child: ChannelCard(
              name: channel.name,
              logo: channel.logo,
              note: note,
              onPressed: () => unawaited(_play(context, channel)),
              onLongPress: () => unawaited(_menu(context, channel)),
            ),
          ),
        );
      },
    ),
  );

  Future<void> _play(BuildContext context, LiveChannel channel) async {
    final found = await ChannelHistory.locate(catalog, channel);
    if (!context.mounted) return;
    if (found != null) {
      return playChannel(context, found, client, catalog, favorites);
    }
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(
        SnackBar(
          content: Text(
            tr(
              '« ${channel.name} » est introuvable chez ce fournisseur.',
              '“${channel.name}” can’t be found with this provider.',
            ),
          ),
        ),
      );
  }

  Future<void> _menu(BuildContext context, LiveChannel channel) async {
    final action = await cardMenu(
      context,
      title: channel.name,
      removeLabel: tr('Retirer de l’historique', 'Remove from history'),
    );
    if (action == CardAction.remove) history.forget(channel);
  }
}
