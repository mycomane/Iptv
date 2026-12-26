import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../catalog/catalog.dart';
import '../catalog/catalog_sync.dart';
import '../favorites/favorites.dart';
import '../favorites/library_database.dart';
import '../playback/journal.dart';
import '../vod/models.dart';
import '../vod/vod_sync.dart';
import '../vod/watching.dart';
import '../xtream/client.dart';
import '../xtream/models.dart';
import '../version.dart';
import 'channel_tile.dart';
import 'favorites_list.dart';
import 'focus_tile.dart';
import 'journal_screen.dart';
import 'panes.dart';
import 'search_screen.dart';
import 'vod_screen.dart';

/// Favoris, catégories et chaînes en direct : côte à côte sur la télé, l'un
/// après l'autre sur l'iPhone. Tout vient de l'appareil, jamais du serveur.
class LiveScreen extends StatefulWidget {
  const LiveScreen({
    super.key,
    required this.client,
    required this.catalog,
    required this.library,
    required this.onEditProfile,
  });

  final XtreamClient client;
  final Catalog catalog;
  final LibraryDatabase library;
  final VoidCallback onEditProfile;

  @override
  State<LiveScreen> createState() => _LiveScreenState();
}

class _LiveScreenState extends State<LiveScreen> with WidgetsBindingObserver {
  late final _favorites = Favorites(
    widget.library,
    widget.catalog,
    widget.client.profile.server,
  );
  late final _sync = CatalogSync(widget.catalog, widget.client, _favorites);
  late final _movies = VodSync(
    TitleKind.movie,
    widget.catalog.vod,
    widget.client,
  );
  late final _series = VodSync(
    TitleKind.series,
    widget.catalog.vod,
    widget.client,
  );
  late final _watching = Watching(
    widget.library,
    widget.catalog.vod,
    widget.client.profile.server,
  );
  late final _categories = widget.catalog.categories();
  LiveCategory? _selected;
  bool _showFavorites = false;

  final _favoritesFocus = FocusNode(debugLabel: 'favoris');

  /// Ligne ouverte dans la colonne de gauche.
  FocusNode? _openedFocus;
  Stream<List<LiveChannel>>? _channels;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _favorites.addListener(_onFavoritesRead);
    unawaited(_sync.refreshIfOld());
  }

  /// L'appli s'ouvre sur les favoris, s'il y en a.
  void _onFavoritesRead() {
    _favorites.removeListener(_onFavoritesRead);
    if (_favorites.items.isNotEmpty && _selected == null) _openFavorites();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _sync.dispose();
    _movies.dispose();
    _series.dispose();
    _favorites.dispose();
    _favoritesFocus.dispose();
    widget.client.close();
    super.dispose();
  }

  /// La télé garde l'appli ouverte des jours : on vérifie aussi à son retour,
  /// sauf pendant la lecture, qui a besoin de toute la connexion.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    if (ModalRoute.of(context)?.isCurrent ?? false) {
      unawaited(_sync.refreshIfOld());
    }
  }

  void _select(LiveCategory? category) => setState(() {
    _selected = category;
    _openedFocus = FocusManager.instance.primaryFocus;
    _showFavorites = false;
    _channels = category == null ? null : widget.catalog.channels(category);
  });

  void _openFavorites() {
    _select(null);
    setState(() {
      _showFavorites = true;
      _openedFocus = _favoritesFocus;
    });
  }

  void _openTitles(VodSync sync) => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => VodScreen(
        sync: sync,
        client: widget.client,
        catalog: widget.catalog.vod,
        watching: _watching,
      ),
    ),
  );

  void _openJournal() => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => JournalScreen(journal: Journal.instance),
    ),
  );

  void _search() => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => ChannelSearchScreen(
        catalog: widget.catalog,
        client: widget.client,
        favorites: _favorites,
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final opened = _selected != null || _showFavorites;
    return SplitView(
      left: _categoryPane(),
      right: opened
          ? (onBack) => BackToOpened(
              opened: _openedFocus,
              child: _openedPane(onBack: onBack),
            )
          : null,
      placeholder: 'Choisis une catégorie.',
      leaveFromRight: _showFavorites,
      onClose: () => _select(null),
    );
  }

  Widget _categoryPane() => ListenableBuilder(
    listenable: _sync,
    builder: (context, _) => Pane(
      title: 'En direct',
      status: _status(),
      footer: 'Version $appVersion',
      actions: [
        HeaderAction(Icons.search, 'Chercher', _search),
        HeaderAction(Icons.refresh, 'Mettre la liste à jour', _sync.refresh),
        HeaderAction(
          Icons.monitor_heart_outlined,
          'Journal des gels',
          _openJournal,
        ),
        HeaderAction(
          Icons.settings,
          'Modifier le profil',
          widget.onEditProfile,
        ),
      ],
      body: Column(
        children: [
          FocusTile(
            label: 'Favoris',
            leading: const Icon(Icons.star),
            selected: _showFavorites,
            focusNode: _favoritesFocus,
            onPressed: _openFavorites,
          ),
          FocusTile(
            label: 'Séries',
            leading: const Icon(Icons.video_library),
            onPressed: () => _openTitles(_series),
          ),
          FocusTile(
            label: 'Films',
            leading: const Icon(Icons.movie),
            onPressed: () => _openTitles(_movies),
          ),
          Expanded(
            child: _sync.hasCatalog
                ? _list(
                    _categories,
                    (category, first) => FocusTile(
                      label: category.name,
                      autofocus: first && !_showFavorites,
                      selected: category.id == _selected?.id,
                      onPressed: () => _select(category),
                    ),
                  )
                : _sync.ready
                ? FirstLoad(
                    message:
                        'Je copie la liste des chaînes sur cet appareil. '
                        'C’est long seulement la première fois.',
                    error: _sync.error,
                    onRetry: _sync.refresh,
                  )
                : const SizedBox.shrink(),
          ),
        ],
      ),
    ),
  );

  Widget _openedPane({VoidCallback? onBack}) => switch (_selected) {
    final category? => _channelPane(category, onBack),
    null => Pane(
      key: const ValueKey('favoris'),
      title: 'Favoris',
      leading: onBack == null ? null : BackButton(onPressed: onBack),
      body: FavoritesList(
        favorites: _favorites,
        catalog: widget.catalog,
        client: widget.client,
        autofocus: true,
      ),
    ),
  };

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
        favorites: _favorites,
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
    final last = _sync.refreshedAt;
    if (last == null) return null;
    if (_sync.refreshing) return 'Mise à jour de la liste…';
    if (_sync.error case final error?) return 'Ancienne liste. $error';
    return '${grouped(_sync.channelCount)} chaînes · ${ageOf(last)}';
  }
}
