import '../lang.dart';

import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../catalog/catalog.dart';
import '../favorites/channel_history.dart';
import '../favorites/favorites.dart';
import '../xtream/client.dart';
import '../xtream/models.dart';
import 'card_menu.dart';
import 'focus_tile.dart';
import 'player_screen.dart';
import 'section.dart';
import 'shop_screen.dart';

Future<void> playChannel(
  BuildContext context,
  LiveChannel channel,
  XtreamClient client,
  Catalog catalog,
  Favorites favorites,
) async {
  if (!await mayWatch(context) || !context.mounted) return;
  final history = ChannelHistory.instance..opened(channel);
  // Une minute à la fois : la télé qu'on éteint ne dit pas qu'elle a fini.
  final minutes = Timer.periodic(const Duration(minutes: 1), (_) {
    final state = WidgetsBinding.instance.lifecycleState;
    if (state == null ||
        state == AppLifecycleState.resumed ||
        state == AppLifecycleState.inactive) {
      history.watched(channel);
    }
  });
  try {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SectionTheme(
          Section.live,
          child: PlayerScreen(
            channel: channel,
            client: client,
            catalog: catalog,
            favorites: favorites,
          ),
        ),
      ),
    );
  } finally {
    minutes.cancel();
  }
}

/// Ligne d'une chaîne : un clic la joue, un appui long l'ajoute aux favoris ou
/// l'en retire.
class ChannelTile extends StatelessWidget {
  const ChannelTile({
    super.key,
    required this.channel,
    required this.client,
    required this.catalog,
    required this.favorites,
    this.category,
    this.onPicked,
    this.autofocus = false,
  });

  final LiveChannel channel;
  final XtreamClient client;
  final Catalog catalog;
  final Favorites favorites;
  final String? category;

  /// Pour choisir la chaîne au lieu de la jouer.
  final VoidCallback? onPicked;
  final bool autofocus;

  Future<void> _toggle(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    if (favorites.contains(channel)) {
      final action = await cardMenu(
        context,
        title: channel.name,
        removeLabel: tr('Retirer de Ma liste', 'Remove from My List'),
      );
      if (action != CardAction.remove) return;
    }
    final added = await favorites.toggle(channel);
    messenger
      ..clearSnackBars()
      ..showSnackBar(
        SnackBar(
          content: Text(
            added
                ? tr(
                    '${channel.name} ajoutée à Ma liste.',
                    '${channel.name} added to My List.',
                  )
                : tr(
                    '${channel.name} retirée de Ma liste.',
                    '${channel.name} removed from My List.',
                  ),
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: favorites,
    builder: (context, _) => FocusTile(
      label: channel.name,
      subtitle: category,
      autofocus: autofocus,
      leading: ChannelLogo(channel.logo),
      trailing: favorites.contains(channel) ? const Icon(Icons.check) : null,
      onPressed:
          onPicked ??
          () => playChannel(context, channel, client, catalog, favorites),
      onLongPress: onPicked != null ? null : () => unawaited(_toggle(context)),
    ),
  );
}

class ChannelLogo extends StatelessWidget {
  const ChannelLogo(this.url, {super.key, this.large = false});

  final String? url;
  final bool large;

  @override
  Widget build(BuildContext context) {
    final icon = Icon(Icons.live_tv, size: large ? 44 : 28);
    final url = this.url;
    return SizedBox(
      width: large ? 120 : 48,
      height: large ? 56 : 32,
      child: url == null
          ? icon
          : Image.network(
              url,
              cacheHeight: large ? 160 : 96,
              errorBuilder: (_, _, _) => icon,
            ),
    );
  }
}
