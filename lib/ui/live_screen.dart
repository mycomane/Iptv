import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../catalog/catalog.dart';
import '../catalog/catalog_sync.dart';
import '../favorites/favorites.dart';
import '../favorites/library_database.dart';
import '../playback/journal.dart';
import '../xtream/client.dart';
import '../xtream/models.dart';
import 'channel_tile.dart';
import 'favorites_list.dart';
import 'focus_tile.dart';
import 'journal_screen.dart';
import 'search_screen.dart';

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
  static const _wide = 700.0;

  late final _favorites = Favorites(
    widget.library,
    widget.catalog,
    widget.client.profile.server,
  );
  late final _sync = CatalogSync(widget.catalog, widget.client, _favorites);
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

  /// Flèche gauche : on revient à la catégorie ouverte, pas à celle qui se
  /// trouve en face de la chaîne.
  KeyEventResult _backToCategory(FocusNode node, KeyEvent event) {
    final opened = _openedFocus;
    if (event is KeyUpEvent ||
        event.logicalKey != LogicalKeyboardKey.arrowLeft ||
        opened?.context == null) {
      return KeyEventResult.ignored;
    }
    opened!.requestFocus();
    return KeyEventResult.handled;
  }

  void _openJournal() => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => JournalScreen(journal: Journal.instance),
    ),
  );

  void _search() => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => SearchScreen(
        catalog: widget.catalog,
        client: widget.client,
        favorites: _favorites,
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= _wide;
    final opened = _selected != null || _showFavorites;
    return PopScope(
      canPop: !opened || (wide && _showFavorites),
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
                      SizedBox(width: 340, child: _categoryPane()),
                      Expanded(
                        child: opened
                            ? Focus(
                                canRequestFocus: false,
                                skipTraversal: true,
                                onKeyEvent: _backToCategory,
                                child: _openedPane(),
                              )
                            : const Center(
                                child: Text('Choisis une catégorie.'),
                              ),
                      ),
                    ],
                  )
                : opened
                ? _openedPane(onBack: () => _select(null))
                : _categoryPane(),
          ),
        ),
      ),
    );
  }

  Widget _categoryPane() => ListenableBuilder(
    listenable: _sync,
    builder: (context, _) => _Pane(
      title: 'En direct',
      status: _status(),
      actions: [
        _action(Icons.search, 'Chercher', _search),
        _action(Icons.refresh, 'Mettre la liste à jour', _sync.refresh),
        _action(Icons.monitor_heart_outlined, 'Journal des gels', _openJournal),
        _action(Icons.settings, 'Modifier le profil', widget.onEditProfile),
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
                : _firstLoad(),
          ),
        ],
      ),
    ),
  );

  Widget _openedPane({VoidCallback? onBack}) => switch (_selected) {
    final category? => _channelPane(category, onBack),
    null => _Pane(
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

  Widget _channelPane(LiveCategory category, VoidCallback? onBack) => _Pane(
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

  /// Rien à montrer encore : première ouverture, ou premier essai manqué.
  Widget _firstLoad() {
    final error = _sync.error;
    if (!_sync.ready) return const SizedBox.shrink();
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          spacing: 16,
          children: [
            if (error == null) const CircularProgressIndicator(),
            Text(
              error ??
                  'Je copie la liste des chaînes sur cet appareil. '
                      'C’est long seulement la première fois.',
              textAlign: TextAlign.center,
            ),
            if (error != null)
              FilledButton(
                autofocus: true,
                onPressed: _sync.refresh,
                child: const Text('Réessayer'),
              ),
          ],
        ),
      ),
    );
  }

  String? _status() {
    final last = _sync.refreshedAt;
    if (last == null) return null;
    if (_sync.refreshing) return 'Mise à jour de la liste…';
    if (_sync.error case final error?) return 'Ancienne liste. $error';
    return '${_grouped(_sync.channelCount)} chaînes · ${_age(last)}';
  }

  /// « 20 002 », avec une espace insécable.
  static String _grouped(int count) =>
      '$count'.replaceAllMapped(RegExp(r'\B(?=(\d{3})+$)'), (_) => '\u00A0');

  static String _age(DateTime last) {
    final age = DateTime.now().difference(last);
    return switch (age) {
      _ when age.inMinutes < 1 => 'à jour',
      _ when age.inHours < 1 => 'il y a ${age.inMinutes} min',
      _ when age.inDays < 1 => 'il y a ${age.inHours} h',
      _ => 'il y a ${age.inDays} j',
    };
  }

  Widget _action(IconData icon, String label, VoidCallback onPressed) =>
      IconButton(
        tooltip: label,
        onPressed: onPressed,
        icon: Icon(icon),
        style: ButtonStyle(
          side: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.focused)
                ? BorderSide(
                    color: Theme.of(context).colorScheme.onSurface,
                    width: 3,
                  )
                : null,
          ),
        ),
      );
}

class _Pane extends StatelessWidget {
  const _Pane({
    super.key,
    required this.title,
    required this.body,
    this.status,
    this.leading,
    this.actions = const [],
  });

  final String title;
  final Widget body;
  final String? status;
  final Widget? leading;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final texts = Theme.of(context).textTheme;
    return FocusTraversalGroup(
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 12, 8),
            child: Row(
              children: [
                ?leading,
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: texts.headlineSmall,
                      ),
                      if (status case final status?)
                        Text(status, maxLines: 2, style: texts.bodySmall),
                    ],
                  ),
                ),
                ...actions,
              ],
            ),
          ),
          Expanded(child: body),
        ],
      ),
    );
  }
}
