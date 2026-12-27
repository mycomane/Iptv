import 'dart:async';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../catalog/catalog.dart';
import '../catalog/catalog_sync.dart';
import '../favorites/favorites.dart';
import '../favorites/library_database.dart';
import '../favorites/now_playing.dart';
import '../hockey/hockey.dart';
import '../playback/journal.dart';
import '../trends/trends.dart';
import '../update/updates.dart';
import '../version.dart';
import '../vod/models.dart';
import '../vod/vod_catalog.dart';
import '../vod/vod_sync.dart';
import '../vod/watching.dart';
import '../xtream/client.dart';
import 'favorites_row.dart';
import 'focus_tile.dart';
import 'hockey_card.dart';
import 'journal_screen.dart';
import 'live_screen.dart';
import 'panes.dart';
import 'poster_grid.dart';
import 'search_screen.dart';
import 'title_actions.dart';
import 'trends_screen.dart';
import 'update_screen.dart';
import 'vod_screen.dart';

typedef _TitleRow = ({String category, List<VodTitle> titles});

/// L'accueil : favoris, titres en cours, séries, films. Tout se dessine à partir
/// de la copie locale; seul le guide des favoris vient du serveur, après coup.
class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    required this.client,
    required this.catalog,
    required this.library,
    required this.onEditProfile,
    this.createHockey = Hockey.new,
    this.createTrends = Trends.new,
    this.createUpdates = Updates.new,
  });

  final XtreamClient client;
  final Catalog catalog;
  final LibraryDatabase library;
  final VoidCallback onEditProfile;
  final Hockey Function() createHockey;
  final Trends Function() createTrends;
  final Updates Function() createUpdates;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  static const _rowLength = 20;
  static const _side = EdgeInsets.symmetric(horizontal: 24);

  late final _favorites = Favorites(
    widget.library,
    widget.catalog,
    widget.client.profile.server,
  );
  late final _sync = CatalogSync(widget.catalog, widget.client, _favorites);
  late final _hockey = widget.createHockey();
  late final _trends = widget.createTrends();
  late final _updates = widget.createUpdates();
  late final _nowPlaying = NowPlaying(widget.client);
  late final _watching = Watching(
    widget.library,
    widget.catalog.vod,
    widget.client.profile.server,
  );
  late final _sections = {
    for (final kind in [TitleKind.series, TitleKind.movie])
      kind: VodSync(kind, widget.catalog.vod, widget.client),
  };
  late final _actions = TitleActions(
    client: widget.client,
    catalog: widget.catalog.vod,
    watching: _watching,
  );

  final _rows = <TitleKind, _TitleRow>{};
  final _trending = <TitleKind, List<AvailableTrend>>{};
  final _shownLists = <TitleKind, DateTime>{};
  final _started = <TitleKind, List<Progress>>{};
  final _progress = <StreamSubscription<List<Progress>>>[];
  late final Timer _minute;
  bool _awake = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _favorites.addListener(_onFavorites);
    for (final MapEntry(key: kind, value: sync) in _sections.entries) {
      _progress.add(
        _watching
            .continuing(kind)
            .listen((started) => setState(() => _started[kind] = started)),
      );
      sync.addListener(() => _onSection(sync));
      unawaited(sync.read());
    }
    _hockey.addListener(() => setState(() {}));
    unawaited(_hockey.refreshIfOld());
    _trends.addListener(() {
      for (final kind in _sections.keys) {
        unawaited(_loadTrending(kind));
      }
    });
    unawaited(_trends.refreshIfOld());
    _updates.addListener(() => setState(() {}));
    unawaited(_updates.checkIfOld());
    _minute = Timer.periodic(const Duration(minutes: 1), (_) {
      if (!_visible) return;
      // L'heure avance : émission en cours, match qui approche.
      setState(() {});
      unawaited(_hockey.refreshIfOld());
      unawaited(_trends.refreshIfOld());
      unawaited(_updates.checkIfOld());
      _loadGuide();
    });
    unawaited(_sync.refreshIfOld());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _minute.cancel();
    for (final subscription in _progress) {
      unawaited(subscription.cancel());
    }
    _sync.dispose();
    for (final sync in _sections.values) {
      sync.dispose();
    }
    _nowPlaying.dispose();
    _hockey.dispose();
    _trends.dispose();
    _updates.dispose();
    _favorites.dispose();
    widget.client.close();
    super.dispose();
  }

  /// L'accueil est devant, et la télé allumée : la lecture, elle, a besoin de
  /// toute la connexion.
  bool get _visible =>
      mounted && _awake && (ModalRoute.of(context)?.isCurrent ?? false);

  /// La télé garde l'appli ouverte des jours : on vérifie aussi à son retour.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _awake = state == AppLifecycleState.resumed;
    if (!_visible) return;
    unawaited(_sync.refreshIfOld());
    _loadGuide();
  }

  void _onFavorites() {
    setState(() {});
    // Pendant le premier dessin, l'écran n'est pas encore « devant ».
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadGuide());
  }

  void _loadGuide() {
    if (!_visible) return;
    unawaited(
      _nowPlaying.refresh([
        for (final f in _favorites.items)
          if (f.state == FavoriteState.ready) f.channel.streamId,
      ], () => _visible),
    );
  }

  /// Une nouvelle liste de films ou de séries est arrivée.
  void _onSection(VodSync sync) {
    final at = sync.refreshedAt;
    if (at == null || at == _shownLists[sync.kind]) return;
    _shownLists[sync.kind] = at;
    unawaited(_loadRow(sync.kind));
    unawaited(_loadTrending(sync.kind));
  }

  /// La dernière catégorie ouverte dans la section, sinon la première.
  Future<void> _loadRow(TitleKind kind) async {
    final catalog = widget.catalog.vod;
    final categories = await catalog.categories(kind);
    if (categories.isEmpty) return;
    final wanted = await _watching.homeCategory(kind);
    final category =
        categories.where((c) => c.name == wanted).firstOrNull ??
        categories.first;
    final titles = await catalog.titles(kind, category, limit: _rowLength);
    if (!mounted) return;
    setState(() => _rows[kind] = (category: category.name, titles: titles));
  }

  /// Les tendances, moins ce que le fournisseur n'offre pas.
  Future<void> _loadTrending(TitleKind kind) async {
    final trends = _trends.of(kind);
    final found = await widget.catalog.vod.available(
      kind,
      trends,
      limit: _rowLength,
    );
    // Un classement plus récent est arrivé entre-temps.
    if (!mounted || !identical(trends, _trends.of(kind))) return;
    setState(() => _trending[kind] = found);
  }

  Future<void> _push(Widget screen) async {
    await Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => screen));
    _loadGuide();
  }

  Future<void> _openSection(TitleKind kind) async {
    await _push(
      VodScreen(
        sync: _sections[kind]!,
        client: widget.client,
        catalog: widget.catalog.vod,
        watching: _watching,
      ),
    );
    if (mounted) await _loadRow(kind);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Focus(
      canRequestFocus: false,
      skipTraversal: true,
      onKeyEvent: _onKey,
      child: SafeArea(
        child: ListenableBuilder(
          listenable: _sync,
          builder: (context, _) => Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _bar(),
              // Même sans liste : c'est peut-être ce que la mise à jour corrige.
              if (_updates.available case final release?)
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 560),
                    child: FocusTile(
                      label: 'Mise à jour ${release.version}',
                      subtitle: release.notes,
                      leading: const Icon(Icons.system_update, size: 32),
                      onPressed: () => _push(
                        UpdateScreen(updates: _updates, release: release),
                      ),
                    ),
                  ),
                ),
              Expanded(
                child: _sync.hasCatalog
                    ? _content()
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
      ),
    ),
  );

  /// Haut et bas passent à la rangée voisine. Laissé à lui-même, Flutter saute
  /// par-dessus une rangée trop courte pour se trouver en face.
  static KeyEventResult _onKey(FocusNode screen, KeyEvent event) {
    final down = event.logicalKey == LogicalKeyboardKey.arrowDown;
    final up = event.logicalKey == LogicalKeyboardKey.arrowUp;
    final from = FocusManager.instance.primaryFocus?.rect;
    if (event is KeyUpEvent || !(down || up) || from == null) {
      return KeyEventResult.ignored;
    }
    double gap(FocusNode n) =>
        down ? n.rect.top - from.bottom : from.top - n.rect.bottom;
    double aside(FocusNode n) => (n.rect.center.dx - from.center.dx).abs();
    final beyond = screen.traversalDescendants.where((n) => gap(n) >= 0);
    if (beyond.isEmpty) return KeyEventResult.handled;
    final nearest = beyond.map(gap).reduce(min);
    final next = beyond
        .where((n) => gap(n) < nearest + 20)
        .reduce((a, b) => aside(b) < aside(a) ? b : a);
    FocusTraversalPolicy.defaultTraversalRequestFocusCallback(
      next,
      alignmentPolicy: down
          ? ScrollPositionAlignmentPolicy.keepVisibleAtEnd
          : ScrollPositionAlignmentPolicy.keepVisibleAtStart,
    );
    return KeyEventResult.handled;
  }

  /// Première rangée « Continuer à regarder » qui n'est pas vide.
  TitleKind? get _firstStarted =>
      _sections.keys.where((k) => _started[k]?.isNotEmpty ?? false).firstOrNull;

  static String _name(TitleKind kind) =>
      kind == TitleKind.series ? 'Séries' : 'Films';

  Widget _bar() {
    final nothingBelow =
        _favorites.ready &&
        _favorites.items.isEmpty &&
        _started.length == _sections.length &&
        _firstStarted == null;
    return FocusTraversalGroup(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 16, 24, 4),
        child: Wrap(
          spacing: 10,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            _button(
              Icons.live_tv,
              'Chaînes',
              () => _push(
                LiveScreen(
                  client: widget.client,
                  catalog: widget.catalog,
                  sync: _sync,
                  favorites: _favorites,
                ),
              ),
              autofocus: nothingBelow,
            ),
            _button(
              Icons.video_library,
              'Séries',
              () => _openSection(TitleKind.series),
            ),
            _button(Icons.movie, 'Films', () => _openSection(TitleKind.movie)),
            HeaderAction(
              Icons.search,
              'Chercher une chaîne',
              () => _push(
                ChannelSearchScreen(
                  catalog: widget.catalog,
                  client: widget.client,
                  favorites: _favorites,
                ),
              ),
            ),
            HeaderAction(
              Icons.monitor_heart_outlined,
              'Journal des gels',
              () => _push(JournalScreen(journal: Journal.instance)),
            ),
            HeaderAction(
              Icons.trending_up,
              'Tendances',
              () => _push(TrendsScreen(trends: _trends)),
            ),
            HeaderAction(
              Icons.settings,
              'Modifier le profil',
              widget.onEditProfile,
            ),
          ],
        ),
      ),
    );
  }

  Widget _button(
    IconData icon,
    String label,
    VoidCallback onPressed, {
    bool autofocus = false,
  }) {
    final colors = Theme.of(context).colorScheme;
    return FilledButton.icon(
      autofocus: autofocus,
      onPressed: onPressed,
      icon: Icon(icon),
      label: Text(label),
      style: ButtonStyle(
        backgroundColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.focused)
              ? colors.onSurface
              : colors.surfaceContainer,
        ),
        foregroundColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.focused)
              ? colors.surface
              : colors.onSurface,
        ),
      ),
    );
  }

  Widget _content() {
    final texts = Theme.of(context).textTheme;
    return SingleChildScrollView(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (_sync.error case final error?)
            Padding(
              padding: _side,
              child: Text('Ancienne liste. $error', style: texts.bodySmall),
            ),
          if (_hockey.next case final game?)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
              child: HockeyCard(
                hockey: _hockey,
                game: game,
                catalog: widget.catalog,
                client: widget.client,
                favorites: _favorites,
              ),
            ),
          if (_favorites.items.isNotEmpty)
            _HomeRow(
              title: 'Favoris',
              height: FavoritesRow.height,
              child: FavoritesRow(
                favorites: _favorites,
                nowPlaying: _nowPlaying,
                catalog: widget.catalog,
                client: widget.client,
                padding: _side,
              ),
            )
          else if (_favorites.ready)
            const Padding(
              padding: EdgeInsets.fromLTRB(24, 16, 24, 8),
              child: Text(
                'Aucun favori. Ouvre « Chaînes », puis maintiens OK sur une '
                'chaîne pour l’ajouter ici.',
              ),
            ),
          for (final kind in _sections.keys)
            if (_started[kind] case final started? when started.isNotEmpty)
              _posters(
                'Continuer à regarder · ${_name(kind)}',
                [
                  for (final p in started.take(_rowLength))
                    (p.item.groupKey, _actions.started(context, p)),
                ],
                autofocus:
                    _favorites.ready &&
                    _favorites.items.isEmpty &&
                    _started.length == _sections.length &&
                    kind == _firstStarted,
              ),
          for (final kind in _sections.keys)
            if (_trending[kind] case final found? when found.isNotEmpty)
              _posters('${_name(kind)} · Tendances de la semaine', [
                for (final t in found)
                  ('${t.versions.first.id}', _actions.trending(context, t)),
              ]),
          for (final kind in _sections.keys)
            if (_rows[kind] case final row?)
              _posters('${_name(kind)} · ${row.category}', [
                for (final t in row.titles)
                  ('${t.id}', _actions.poster(context, t)),
              ]),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
            child: Text(
              [
                if (_sync.refreshing)
                  'Mise à jour de la liste…'
                else if (_sync.refreshedAt case final at?)
                  '${grouped(_sync.channelCount)} chaînes · ${ageOf(at)}',
                if (_trends.enabled) 'Tendances : TMDB',
                'Version $appVersion',
              ].join(' · '),
              style: texts.bodySmall,
            ),
          ),
        ],
      ),
    );
  }

  Widget _posters(
    String title,
    List<(String, Poster)> posters, {
    bool autofocus = false,
  }) => _HomeRow(
    title: title,
    height: PosterTile.size.height,
    child: ListView.separated(
      scrollDirection: Axis.horizontal,
      padding: _side,
      itemCount: posters.length,
      separatorBuilder: (_, _) => const SizedBox(width: 14),
      itemBuilder: (_, i) => SizedBox(
        key: ValueKey(posters[i].$1),
        width: PosterTile.size.width,
        child: PosterTile(posters[i].$2, autofocus: autofocus && i == 0),
      ),
    ),
  );
}

/// Un titre et une rangée. Le focus garde la rangée entière à l'écran, titre
/// compris.
class _HomeRow extends StatelessWidget {
  const _HomeRow({
    required this.title,
    required this.height,
    required this.child,
  });

  final String title;
  final double height;
  final Widget child;

  /// Au bout de la rangée, on y reste : sans cela, le focus sauterait dans une
  /// autre.
  static KeyEventResult _onKey(FocusNode row, KeyEvent event) {
    final right = event.logicalKey == LogicalKeyboardKey.arrowRight;
    final left = event.logicalKey == LogicalKeyboardKey.arrowLeft;
    final at = FocusManager.instance.primaryFocus?.rect.center.dx;
    if (event is KeyUpEvent || !(left || right) || at == null) {
      return KeyEventResult.ignored;
    }
    final more = row.traversalDescendants.any(
      (n) => right ? n.rect.center.dx > at + 1 : n.rect.center.dx < at - 1,
    );
    return more ? KeyEventResult.ignored : KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) => Focus(
    canRequestFocus: false,
    skipTraversal: true,
    onKeyEvent: _onKey,
    onFocusChange: (focused) {
      if (!focused) return;
      // Après le défilement que fait déjà Flutter.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!context.mounted) return;
        unawaited(
          Scrollable.ensureVisible(
            context,
            alignment: 0.4,
            duration: const Duration(milliseconds: 200),
          ),
        );
      });
    },
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 14, 24, 8),
          child: Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.titleMedium,
          ),
        ),
        SizedBox(height: height, child: child),
      ],
    ),
  );
}
