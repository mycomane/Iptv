import 'package:material_ui/material_ui.dart';

import '../xtream/client.dart';
import '../xtream/models.dart';
import 'focus_tile.dart';
import 'player_screen.dart';

/// Catégories et chaînes en direct : côte à côte sur la télé, l'une après
/// l'autre sur l'iPhone.
class LiveScreen extends StatefulWidget {
  const LiveScreen({
    super.key,
    required this.client,
    required this.onEditProfile,
  });

  final XtreamClient client;
  final VoidCallback onEditProfile;

  @override
  State<LiveScreen> createState() => _LiveScreenState();
}

class _LiveScreenState extends State<LiveScreen> {
  static const _wide = 700.0;

  late Future<List<LiveCategory>> _categories = widget.client.liveCategories();
  LiveCategory? _selected;
  Future<List<LiveChannel>>? _channels;

  @override
  void dispose() {
    widget.client.close();
    super.dispose();
  }

  void _select(LiveCategory? category) => setState(() {
    _selected = category;
    _channels = category == null ? null : widget.client.liveChannels(category);
  });

  void _play(LiveChannel channel) => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => PlayerScreen(
        title: channel.name,
        source: widget.client.liveStreamUri(channel),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= _wide;
    final selected = _selected;
    return PopScope(
      canPop: selected == null,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _select(null);
      },
      child: Scaffold(
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.only(top: 16),
            child: wide
                ? Row(
                    children: [
                      SizedBox(width: 320, child: _categoryPane()),
                      Expanded(
                        child: selected == null
                            ? const Center(
                                child: Text('Choisis une catégorie.'),
                              )
                            : _channelPane(selected),
                      ),
                    ],
                  )
                : selected == null
                ? _categoryPane()
                : _channelPane(selected, onBack: () => _select(null)),
          ),
        ),
      ),
    );
  }

  Widget _categoryPane() => _Pane(
    title: 'En direct',
    action: IconButton(
      tooltip: 'Modifier le profil',
      onPressed: widget.onEditProfile,
      icon: const Icon(Icons.settings),
    ),
    future: _categories,
    empty: 'Aucune catégorie.',
    onRetry: () => setState(() => _categories = widget.client.liveCategories()),
    itemBuilder: (category, first) => FocusTile(
      label: category.name,
      autofocus: first,
      selected: category.id == _selected?.id,
      onPressed: () => _select(category),
    ),
  );

  Widget _channelPane(LiveCategory category, {VoidCallback? onBack}) => _Pane(
    key: ValueKey(category.id),
    title: category.name,
    leading: onBack == null ? null : BackButton(onPressed: onBack),
    future: _channels!,
    empty: 'Aucune chaîne dans cette catégorie.',
    onRetry: () => _select(category),
    itemBuilder: (channel, first) => FocusTile(
      label: channel.name,
      autofocus: first,
      leading: _Logo(channel.logo),
      onPressed: () => _play(channel),
    ),
  );
}

class _Pane<T> extends StatelessWidget {
  const _Pane({
    super.key,
    required this.title,
    required this.future,
    required this.empty,
    required this.onRetry,
    required this.itemBuilder,
    this.leading,
    this.action,
  });

  final String title;
  final Future<List<T>> future;
  final String empty;
  final VoidCallback onRetry;
  final Widget Function(T item, bool first) itemBuilder;
  final Widget? leading;
  final Widget? action;

  @override
  Widget build(BuildContext context) => FocusTraversalGroup(
    child: Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 12, 8),
          child: Row(
            children: [
              ?leading,
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
              ),
              ?action,
            ],
          ),
        ),
        Expanded(
          child: FutureBuilder(
            future: future,
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done) {
                return const Center(child: CircularProgressIndicator());
              }
              if (snapshot.error case final error?) {
                return _Message(
                  error is XtreamException
                      ? error.message
                      : 'Erreur inattendue.',
                  onRetry: onRetry,
                );
              }
              final items = snapshot.data!;
              if (items.isEmpty) return _Message(empty);
              return ListView.builder(
                itemCount: items.length,
                itemBuilder: (_, i) => itemBuilder(items[i], i == 0),
              );
            },
          ),
        ),
      ],
    ),
  );
}

class _Message extends StatelessWidget {
  const _Message(this.text, {this.onRetry});

  final String text;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        spacing: 16,
        children: [
          Text(text, textAlign: TextAlign.center),
          if (onRetry != null)
            FilledButton(
              autofocus: true,
              onPressed: onRetry,
              child: const Text('Réessayer'),
            ),
        ],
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
