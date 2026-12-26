import 'package:material_ui/material_ui.dart';

import '../xtream/client.dart';
import '../xtream/models.dart';
import 'focus_tile.dart';
import 'player_screen.dart';

/// Ligne d'une chaîne; un clic lance la lecture.
class ChannelTile extends StatelessWidget {
  const ChannelTile({
    super.key,
    required this.channel,
    required this.client,
    this.category,
    this.autofocus = false,
  });

  final LiveChannel channel;
  final XtreamClient client;
  final String? category;
  final bool autofocus;

  @override
  Widget build(BuildContext context) => FocusTile(
    label: channel.name,
    subtitle: category,
    autofocus: autofocus,
    leading: _Logo(channel.logo),
    onPressed: () => Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PlayerScreen(
          title: channel.name,
          source: client.liveStreamUri(channel),
        ),
      ),
    ),
  );
}

class _Logo extends StatelessWidget {
  const _Logo(this.url);

  final String? url;

  @override
  Widget build(BuildContext context) {
    const icon = Icon(Icons.live_tv, size: 28);
    final url = this.url;
    return SizedBox(
      width: 48,
      height: 32,
      child: url == null
          ? icon
          : Image.network(
              url,
              cacheHeight: 96,
              errorBuilder: (_, _, _) => icon,
            ),
    );
  }
}
