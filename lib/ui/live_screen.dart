import '../lang.dart';

import 'package:material_ui/material_ui.dart';

import '../catalog/catalog.dart';
import '../catalog/catalog_sync.dart';
import '../favorites/favorites.dart';
import '../xtream/client.dart';
import '../xtream/models.dart';
import 'channel_tile.dart';
import 'focus_tile.dart';
import 'panes.dart';
import 'section.dart';
import 'search_screen.dart';
import 'touch.dart';

/// Catégories et chaînes en direct : côte à côte sur la télé, l'une après l'autre
/// sur l'iPhone. Tout vient de l'appareil, jamais du serveur.
class LiveScreen extends StatefulWidget {
  const LiveScreen({
    super.key,
    required this.client,
    required this.catalog,
    required this.sync,
    required this.favorites,
  });

  final XtreamClient client;
  final Catalog catalog;
  final CatalogSync sync;
  final Favorites favorites;

  @override
  State<LiveScreen> createState() => _LiveScreenState();
}

class _LiveScreenState extends State<LiveScreen> {
  late final _categories = widget.catalog.categories();
  LiveCategory? _selected;

  /// Ligne ouverte dans la colonne de gauche.
  FocusNode? _openedFocus;
  Stream<List<LiveChannel>>? _channels;

  void _select(LiveCategory? category) => setState(() {
    _selected = category;
    _openedFocus = FocusManager.instance.primaryFocus;
    _channels = category == null ? null : widget.catalog.channels(category);
  });

  void _search() => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => ChannelSearchScreen(
        catalog: widget.catalog,
        client: widget.client,
        favorites: widget.favorites,
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    return SplitView(
      left: _categoryPane(),
      right: _selected != null
          ? (onBack) => BackToOpened(
              opened: _openedFocus,
              child: _channelPane(_selected!, onBack),
            )
          : null,
      placeholder: tr('Choisis une catégorie.', 'Choose a category.'),
      onClose: () => _select(null),
    );
  }

  Widget _categoryPane() => ListenableBuilder(
    listenable: widget.sync,
    builder: (context, _) => Pane(
      title: tr('En direct', 'Live'),
      section: Section.live,
      leading: const ScreenBack(),
      status: _status(),
      actions: [
        HeaderAction(Icons.search, tr('Chercher', 'Search'), _search),
        HeaderAction(
          Icons.refresh,
          tr('Mettre la liste à jour', 'Update the list'),
          widget.sync.refresh,
        ),
      ],
      body: widget.sync.hasCatalog
          ? _list(
              _categories,
              (category, first) => FocusTile(
                label: category.name,
                autofocus: first,
                selected: category.id == _selected?.id,
                onPressed: () => _select(category),
              ),
            )
          : widget.sync.ready
          ? FirstLoad(
              message: tr(
                'Je copie la liste des chaînes sur cet appareil. '
                    'C’est long seulement la première fois.',
                'Copying the channel list to this device. It’s only slow the first time.',
              ),
              error: widget.sync.error,
              onRetry: widget.sync.refresh,
            )
          : const SizedBox.shrink(),
    ),
  );

  Widget _channelPane(LiveCategory category, VoidCallback? onBack) => Pane(
    key: ValueKey(category.id),
    title: category.name,
    leading: onBack == null ? null : BackButton(onPressed: onBack),
    body: _list(
      _channels!,
      (channel, first) => ChannelTile(
        channel: channel,
        client: widget.client,
        catalog: widget.catalog,
        favorites: widget.favorites,
        autofocus: first,
      ),
    ),
  );

  Widget _list<T>(
    Stream<List<T>> items,
    Widget Function(T item, bool first) tile,
  ) => StreamBuilder(
    stream: items,
    builder: (_, snapshot) {
      final items = snapshot.data;
      if (items == null) return const SizedBox.shrink();
      return ListView.builder(
        itemCount: items.length,
        itemBuilder: (_, i) => tile(items[i], i == 0),
      );
    },
  );

  String? _status() {
    final last = widget.sync.refreshedAt;
    if (last == null) return null;
    if (widget.sync.refreshing) {
      return tr('Mise à jour de la liste…', 'Updating the list…');
    }
    if (widget.sync.error case final error?) {
      return tr('Ancienne liste. $error', 'Old list. $error');
    }
    return tr(
      '${grouped(widget.sync.channelCount)} chaînes · ${ageOf(last)}',
      '${grouped(widget.sync.channelCount)} channels · ${ageOf(last)}',
    );
  }
}
