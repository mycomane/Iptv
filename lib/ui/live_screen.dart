import '../lang.dart';

import 'package:material_ui/material_ui.dart';

import '../catalog/catalog.dart';
import '../catalog/catalog_sync.dart';
import '../favorites/channel_history.dart';
import '../favorites/favorites.dart';
import '../favorites/now_playing.dart';
import '../xtream/client.dart';
import '../xtream/models.dart';
import 'category_list.dart';
import 'channel_card.dart';
import 'channel_tile.dart';
import 'favorites_row.dart';
import 'film_screen.dart';
import 'panes.dart';
import 'rows.dart';
import 'search_screen.dart';
import 'section.dart';
import 'touch.dart';
import 'trend_rows.dart';

/// Les chaînes les plus regardées, les dernières et Ma liste, puis les
/// catégories. Tout vient de l'appareil, jamais du serveur.
class LiveScreen extends StatefulWidget {
  const LiveScreen({
    super.key,
    required this.client,
    required this.catalog,
    required this.sync,
    required this.favorites,
    required this.nowPlaying,
  });

  final XtreamClient client;
  final Catalog catalog;
  final CatalogSync sync;
  final Favorites favorites;
  final NowPlaying nowPlaying;

  @override
  State<LiveScreen> createState() => _LiveScreenState();
}

class _LiveScreenState extends State<LiveScreen> {
  late final _categories = widget.catalog.categories();
  final _history = ChannelHistory.instance;
  final _featuredFocus = FocusNode(debugLabel: 'en vedette');
  final _scroll = KeptScroll();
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
  void dispose() {
    _scroll.dispose();
    _featuredFocus.dispose();
    super.dispose();
  }

  /// Quelque chose à montrer avant les catégories.
  bool get _hasFeatured =>
      !_history.isEmpty || widget.favorites.items.isNotEmpty;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([_history, widget.favorites]),
    builder: (context, _) {
      final wide = SplitView.isWide(context);
      return SplitView(
        left: _categoryPane(wide),
        right: _selected != null
            ? (onBack) => BackToOpened(
                opened: _openedFocus,
                child: _channelPane(_selected!, onBack),
              )
            : wide && _hasFeatured
            ? (_) => _featuredPane()
            : null,
        placeholder: tr('Choisis une catégorie.', 'Choose a category.'),
        leaveFromRight: _selected == null,
        onClose: () => _select(null),
      );
    },
  );

  /// Les plus regardées, les dernières, Ma liste.
  Widget _featured({FocusNode? opened}) {
    final most = _history.most();
    final recent = _history.recent();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (recent.isNotEmpty) ...[
          WindowHeader(
            title: tr('Tes plus regardées', 'Your most watched'),
            window: _history.window,
            onChosen: _history.choose,
          ),
          if (most.isEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 12, 24, 8),
              child: Text(
                tr(
                  'Rien à montrer pour cette période.',
                  'Nothing to show for this period.',
                ),
              ),
            )
          else
            _watchedRow(
              key: ValueKey(_history.window),
              channels: [
                for (final m in most)
                  (channel: m.channel, note: spoken(m.time)),
              ],
              opened: opened,
            ),
          _watchedRow(
            title: tr('Continuer à regarder', 'Continue watching'),
            channels: [
              for (final r in recent) (channel: r.channel, note: _agoOf(r.at)),
            ],
            opened: opened,
          ),
        ],
        if (widget.favorites.items.isNotEmpty)
          LabeledRow(
            title: tr('Ma liste', 'My List'),
            height: ChannelCard.size.height,
            child: FavoritesRow(
              favorites: widget.favorites,
              nowPlaying: widget.nowPlaying,
              catalog: widget.catalog,
              client: widget.client,
              padding: rowSide,
              opened: opened,
            ),
          ),
      ],
    );
  }

  static String _agoOf(DateTime at) =>
      DateTime.now().difference(at).inMinutes < 1
      ? tr('à l’instant', 'just now')
      : ageOf(at);

  Widget _watchedRow({
    Key? key,
    String? title,
    required List<({LiveChannel channel, String note})> channels,
    required FocusNode? opened,
  }) => WatchedChannelsRow(
    key: key,
    title: title,
    channels: channels,
    history: _history,
    catalog: widget.catalog,
    client: widget.client,
    favorites: widget.favorites,
    opened: opened,
  );

  Widget _featuredPane() => RowScreen(
    child: SingleChildScrollView(
      key: const ValueKey('en vedette'),
      padding: const EdgeInsets.only(bottom: 24),
      child: _featured(opened: _featuredFocus),
    ),
  );

  Widget _categoryPane(bool wide) => ListenableBuilder(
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
          ? Column(
              children: [
                if (wide && _hasFeatured)
                  FeaturedTile(
                    focusNode: _featuredFocus,
                    selected: _selected == null,
                    onPressed: () => _select(null),
                  ),
                Expanded(
                  child: StreamBuilder(
                    stream: _categories,
                    builder: (_, snapshot) => CategoryList(
                      controller: _scroll,
                      // Sur un téléphone, tout se suit dans la même page.
                      featured: !wide && _hasFeatured ? _featured() : null,
                      categories: snapshot.data ?? const [],
                      selected: _selected,
                      autofocus: !_hasFeatured,
                      onPressed: _select,
                    ),
                  ),
                ),
              ],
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
