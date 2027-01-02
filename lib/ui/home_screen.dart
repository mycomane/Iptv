import '../lang.dart';

import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../catalog/catalog.dart';
import '../catalog/catalog_sync.dart';
import '../favorites/channel_history.dart';
import '../favorites/favorites.dart';
import '../favorites/library_database.dart';
import '../favorites/now_playing.dart';
import '../hockey/hockey.dart';
import '../playback/journal.dart';
import '../sheet/title_sheets.dart';
import '../shop/storefront.dart';
import '../sync/sync.dart';
import '../team/team.dart';
import '../trends/trending.dart';
import '../trends/trends.dart';
import '../update/updates.dart';
import '../version.dart';
import '../vod/models.dart';
import '../vod/my_list.dart';
import '../vod/new_episodes.dart';
import '../vod/vod_sync.dart';
import '../vod/watching.dart';
import '../xtream/client.dart';
import 'account_screen.dart';
import 'channel_card.dart';
import 'favorites_row.dart';
import 'focus_tile.dart';
import 'hockey_card.dart';
import 'journal_screen.dart';
import 'live_screen.dart';
import 'panes.dart';
import 'rows.dart';
import 'search_screen.dart';
import 'saved_titles_row.dart';
import 'section.dart';
import 'settings_screen.dart';
import 'shop_screen.dart';
import 'sync_screen.dart';
import 'team_card.dart';
import 'title_actions.dart';
import 'touch.dart';
import 'trend_rows.dart';
import 'trends_screen.dart';
import 'update_screen.dart';
import 'vod_screen.dart';

typedef _TitleRow = ({String category, List<VodTitle> titles});

/// L'accueil : tendances, titres en cours, chaînes favorites, puis le reste. Tout
/// se dessine à partir de la copie locale; seul le guide des favoris vient du serveur, après coup.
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
    this.createSync = Sync.new,
  });

  final XtreamClient client;
  final Catalog catalog;
  final LibraryDatabase library;
  final VoidCallback onEditProfile;
  final Hockey Function() createHockey;
  final Trends Function() createTrends;
  final Updates Function() createUpdates;
  final Sync Function(LibraryDatabase, Uri) createSync;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  static const _rowLength = 20;

  late final _favorites = Favorites(
    widget.library,
    widget.catalog,
    widget.client.profile.server,
  );
  late final _sync = CatalogSync(widget.catalog, widget.client, _favorites);
  late final _hockey = widget.createHockey();
  late final _trends = widget.createTrends();
  late final _trending = Trending(_trends, widget.catalog.vod);
  late final _updates = widget.createUpdates();
  late final _devices =
      widget.createSync(widget.library, widget.client.profile.server)
        ..busy = (() => !_visible)
        ..relink = () async {
          if (_sync.hasCatalog) await _favorites.relink();
        };

  /// Version des magasins : achat, compte, et rien qui soit réservé à un usage
  /// personnel (horaire de la LNH, TMDB, mises à jour hors magasin).
  late final _store = Storefront.of(context);
  late final _team = Team();
  String? _accountId;
  bool _linking = false;
  late final _nowPlaying = _store == null
      ? NowPlaying(widget.client)
      // Assez loin pour annoncer le match de ce soir.
      : NowPlaying(widget.client, ahead: 30);
  late final _watching = Watching(
    widget.library,
    widget.catalog.vod,
    widget.client.profile.server,
  );
  late final _myList = MyList(
    widget.library,
    widget.catalog.vod,
    widget.client.profile.server,
  );
  late final _news = NewEpisodes(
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
    myList: _myList,
    news: _news,
    sheets: TitleSheets(_trends),
    trends: _trending,
  );

  final _rows = <TitleKind, _TitleRow>{};
  final _shownLists = <TitleKind, DateTime>{};
  final _started = <TitleKind, List<Progress>>{};
  final _saved = <TitleKind, List<SavedTitle>>{};
  final _watched = <StreamSubscription<Object?>>[];
  late final Timer _minute;
  bool _awake = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _favorites.addListener(_onFavorites);
    for (final MapEntry(key: kind, value: sync) in _sections.entries) {
      _watched.add(
        _myList.of(kind).listen((s) => setState(() => _saved[kind] = s)),
      );
      _watched.add(
        _watching
            .continuing(kind)
            .listen((started) => setState(() => _started[kind] = started)),
      );
      sync.addListener(() => _onSection(sync));
      unawaited(sync.read());
    }
    _news.addListener(() => setState(() {}));
    WidgetsBinding.instance.addPostFrameCallback((_) => _checkNews());
    _hockey.addListener(() => setState(() {}));
    _refreshExtras();
    _trending.addListener(() => setState(() {}));
    // Relu dès maintenant, pour que « Chaînes » s'ouvre avec ses rangées.
    ChannelHistory.instance;
    _updates.addListener(() => setState(() {}));
    _devices.addListener(() => unawaited(_loadSheets()));
    final started = _devices.start();
    if (_store case final store?) {
      _accountId = store.account.id;
      _team.addListener(_onStore);
      unawaited(_team.load());
      store.license.addListener(_onStore);
      store.account.addListener(_onAccount);
      store.eraseOnline = () => _devices.leave(everywhere: true);
      unawaited(started.then((_) => _followAccount()));
    } else {
      unawaited(started);
    }
    _minute = Timer.periodic(const Duration(minutes: 1), (_) {
      if (!_visible) return;
      // L'heure avance : émission en cours, match qui approche.
      setState(() {});
      _refreshExtras();
      unawaited(_devices.run());
      if (_devices.code == null) unawaited(_followAccount());
      _loadGuide();
      _checkNews();
    });
    unawaited(_sync.refreshIfOld());
  }

  void _refreshExtras() {
    if (_store != null) return;
    unawaited(_hockey.refreshIfOld());
    unawaited(_trends.refreshIfOld());
    unawaited(_updates.checkIfOld());
  }

  void _onStore() => setState(() {});

  void _onAccount() {
    setState(() {});
    final id = _store!.account.id;
    if (id == _accountId) return;
    _accountId = id;
    unawaited(id == null ? _devices.leave() : _followAccount());
  }

  /// Ma liste suit le compte : son premier appareil y a déposé un code.
  Future<void> _followAccount() async {
    final account = _store?.account;
    if (account?.id == null || _linking || !_devices.available) return;
    _linking = true;
    try {
      final code = await account!.syncCode(_devices.code);
      if (code != null && mounted && account.id != null) {
        await _devices.adopt(code);
      }
    } finally {
      _linking = false;
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _store?.license.removeListener(_onStore);
    _store?.account.removeListener(_onAccount);
    _team.dispose();
    _minute.cancel();
    for (final subscription in _watched) {
      unawaited(subscription.cancel());
    }
    _sync.dispose();
    for (final sync in _sections.values) {
      sync.dispose();
    }
    _news.dispose();
    _nowPlaying.dispose();
    _hockey.dispose();
    _trending.dispose();
    _trends.dispose();
    _updates.dispose();
    _devices.dispose();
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
    // En partant : la télé qu'on éteint pendant un film doit dire où il en est.
    if (_awake || state == AppLifecycleState.hidden) unawaited(_devices.run());
    if (!_visible) return;
    unawaited(_sync.refreshIfOld());
    _loadGuide();
    _checkNews();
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

  /// Pour proposer l'épisode suivant d'une série regardée ailleurs, il faut la
  /// liste de ses épisodes.
  Future<void> _loadSheets() => _watching.loadSheets(_fetchSheet);

  Future<Object?> _fetchSheet(int id) async {
    try {
      return mounted ? await widget.client.seriesSheet(id) : null;
    } on Exception {
      return null;
    }
  }

  void _checkNews() {
    if (!_visible) return;
    unawaited(_news.check(_fetchSheet, keepGoing: () => _visible));
  }

  /// Une nouvelle liste de films ou de séries est arrivée.
  void _onSection(VodSync sync) {
    final at = sync.refreshedAt;
    if (at == null || at == _shownLists[sync.kind]) return;
    _shownLists[sync.kind] = at;
    unawaited(_loadRow(sync.kind));
    unawaited(_trending.reload(sync.kind));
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

  Future<void> _push(Widget screen) async {
    await Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => screen));
    unawaited(_devices.run());
    _loadGuide();
  }

  Future<void> _openSection(TitleKind kind) async {
    await _push(
      SectionTheme(
        Section.of(kind),
        child: VodScreen(
          sync: _sections[kind]!,
          actions: _actions,
          started: _started[kind] ?? const [],
          saved: _saved[kind] ?? const [],
        ),
      ),
    );
    if (mounted) await _loadRow(kind);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: RowScreen(
      child: SafeArea(
        // Les rangées glissent jusqu'au bord, sous la barre de l'iPhone.
        bottom: false,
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
                        message: tr(
                          'Je copie la liste des chaînes sur cet appareil. '
                              'C’est long seulement la première fois.',
                          'Copying the channel list to this device. It’s only slow the first time.',
                        ),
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

  Widget _bar() {
    final phone = MediaQuery.sizeOf(context).width < 600;
    final buttons = [
      _button(
        Section.live,
        tr('Chaînes', 'Channels'),
        () => _push(
          SectionTheme(
            Section.live,
            child: LiveScreen(
              client: widget.client,
              catalog: widget.catalog,
              sync: _sync,
              favorites: _favorites,
              nowPlaying: _nowPlaying,
            ),
          ),
        ),
        // L'accueil s'ouvre tout en haut, sur ses tendances.
        autofocus: true,
      ),
      _button(
        Section.series,
        tr('Séries', 'Series'),
        () => _openSection(TitleKind.series),
      ),
      _button(
        Section.movies,
        tr('Films', 'Movies'),
        () => _openSection(TitleKind.movie),
      ),
      HeaderAction(
        Icons.settings,
        tr('Paramètres', 'Settings'),
        () => _push(SettingsScreen(items: _settings())),
      ),
    ];
    return FocusTraversalGroup(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 16, 24, 4),
        child: phone
            // Tout tient sur une ligne, même sur un petit téléphone.
            ? FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Row(spacing: 8, children: buttons),
              )
            : Wrap(
                spacing: 10,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: buttons,
              ),
      ),
    );
  }

  List<SettingsItem> _settings() => [
    (
      icon: Icons.link,
      label: tr('Connexion', 'Connection'),
      description: tr(
        'L’adresse du serveur, le nom d’utilisateur et le mot de passe de ton '
            'abonnement.',
        'The server address, username and password of your subscription.',
      ),
      onPressed: () {
        // Le formulaire remplace l'accueil, sous cet écran.
        Navigator.of(context).popUntil((route) => route.isFirst);
        widget.onEditProfile();
      },
    ),
    if (_store case final store?) ...[
      (
        icon: Icons.account_circle_outlined,
        label: tr('Mon compte', 'My account'),
        description: tr(
          'Ton compte Trivue, pour retrouver ton achat et ta liste sur un '
              'autre appareil.',
          'Your Trivue account, to get your purchase and your list on another '
              'device.',
        ),
        onPressed: () => _push(AccountScreen(storefront: store)),
      ),
      (
        icon: Icons.workspace_premium_outlined,
        label: tr('Trivue à vie', 'Trivue for life'),
        description: tr(
          'Ton essai gratuit et l’achat unique de Trivue.',
          'Your free trial and the one-time purchase of Trivue.',
        ),
        onPressed: () => _push(ShopScreen(storefront: store)),
      ),
      (
        icon: Icons.sports,
        label: tr('Équipe favorite', 'Favorite team'),
        description: tr(
          'Le prochain match de ton équipe, annoncé à l’accueil.',
          'Your team’s next game, announced on the home screen.',
        ),
        onPressed: () => _push(TeamScreen(team: _team)),
      ),
    ] else ...[
      if (_devices.available)
        (
          icon: Icons.devices,
          label: tr('Mes appareils', 'My devices'),
          description: tr(
            'Relie ta télé et ton téléphone : ta liste et tes reprises suivent '
                'de l’un à l’autre.',
            'Link your TV and your phone: your list and your progress follow '
                'you from one to the other.',
          ),
          onPressed: () => _push(SyncScreen(sync: _devices)),
        ),
      (
        icon: Icons.trending_up,
        label: tr('Tendances', 'Trending'),
        description: tr(
          'La clé TMDB qui donne les films et les séries populaires.',
          'The TMDB key that provides popular movies and series.',
        ),
        onPressed: () => _push(TrendsScreen(trends: _trends)),
      ),
    ],
    (
      icon: Icons.monitor_heart_outlined,
      label: tr('Journal des gels', 'Freeze log'),
      description: tr(
        'Les gels et les coupures, avec l’heure et la cause, pour comprendre '
            'un problème.',
        'Freezes and outages, with their time and cause, to understand a '
            'problem.',
      ),
      onPressed: () => _push(JournalScreen(journal: Journal.instance)),
    ),
    (
      icon: Icons.search,
      label: tr('Chercher une chaîne', 'Search channels'),
      description: tr(
        'Trouve une chaîne par son nom, dans toutes les catégories.',
        'Find a channel by name, across all categories.',
      ),
      onPressed: () => _push(
        ChannelSearchScreen(
          catalog: widget.catalog,
          client: widget.client,
          favorites: _favorites,
        ),
      ),
    ),
  ];

  Widget _button(
    Section section,
    String label,
    VoidCallback onPressed, {
    bool autofocus = false,
  }) {
    final colors = Theme.of(context).colorScheme;
    return FilledButton.icon(
      autofocus: autofocus,
      onPressed: onPressed,
      icon: Icon(section.icon),
      label: Text(label),
      style: ButtonStyle(
        backgroundColor: WidgetStateProperty.resolveWith(
          (states) =>
              states.highlighted ? colors.onSurface : colors.surfaceContainer,
        ),
        foregroundColor: WidgetStateProperty.resolveWith(
          (states) => states.highlighted ? colors.surface : colors.onSurface,
        ),
        iconColor: WidgetStateProperty.resolveWith(
          (states) => states.highlighted ? colors.surface : section.color,
        ),
      ),
    );
  }

  Widget _content() {
    final texts = Theme.of(context).textTheme;
    return SingleChildScrollView(
      padding: EdgeInsets.only(
        bottom: 16 + MediaQuery.paddingOf(context).bottom,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (_sync.error case final error?)
            Padding(
              padding: rowSide,
              child: Text(
                tr('Ancienne liste. $error', 'Old list. $error'),
                style: texts.bodySmall,
              ),
            ),
          TrendRows(actions: _actions, kinds: [..._sections.keys]),
          for (final kind in _sections.keys)
            if (_started[kind] case final started? when started.isNotEmpty)
              SectionTheme(
                Section.of(kind),
                child: PosterRow(
                  title: tr(
                    'Continuer à regarder · ${kindName(kind)}',
                    'Continue watching · ${kindName(kind)}',
                  ),
                  posters: [
                    for (final p in _news.first(started).take(_rowLength))
                      (p.item.groupKey, _actions.started(context, p)),
                  ],
                ),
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
          if (_team.name != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
              child: TeamCard(
                team: _team,
                nowPlaying: _nowPlaying,
                catalog: widget.catalog,
                client: widget.client,
                favorites: _favorites,
              ),
            ),
          if (_favorites.items.isNotEmpty)
            SectionTheme(
              Section.live,
              child: LabeledRow(
                title: tr('Ma liste · Chaînes', 'My List · Channels'),
                height: ChannelCard.size.height,
                child: FavoritesRow(
                  favorites: _favorites,
                  nowPlaying: _nowPlaying,
                  catalog: widget.catalog,
                  client: widget.client,
                  padding: rowSide,
                ),
              ),
            )
          else if (_favorites.ready)
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 16, 24, 8),
              child: Text(
                tr(
                  'Ma liste est vide. Ouvre « Chaînes », puis '
                      '${touchOnly ? 'garde le doigt' : 'maintiens OK'} sur une '
                      'chaîne pour l’ajouter ici.',
                  'My List is empty. Open “Channels”, then ${touchOnly ? 'touch and hold' : 'hold OK on'} a channel to add it here.',
                ),
              ),
            ),
          for (final kind in _sections.keys)
            if (_saved[kind] case final saved? when saved.isNotEmpty)
              SectionTheme(
                Section.of(kind),
                child: SavedTitlesRow(
                  title: tr(
                    'Ma liste · ${kindName(kind)}',
                    'My List · ${kindName(kind)}',
                  ),
                  saved: saved,
                  actions: _actions,
                ),
              ),
          for (final kind in _sections.keys)
            if (_rows[kind] case final row?)
              SectionTheme(
                Section.of(kind),
                child: PosterRow(
                  title: '${kindName(kind)} · ${row.category}',
                  posters: [
                    for (final t in row.titles)
                      ('${t.id}', _actions.poster(context, t)),
                  ],
                ),
              ),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
            child: Text(
              [
                if (_sync.refreshing)
                  tr('Mise à jour de la liste…', 'Updating the list…')
                else if (_sync.refreshedAt case final at?)
                  tr(
                    '${grouped(_sync.channelCount)} chaînes · ${ageOf(at)}',
                    '${grouped(_sync.channelCount)} channels · ${ageOf(at)}',
                  ),
                if (_trends.enabled) 'Tendances : TMDB',
                if (_store case final store?) ?trialLeft(store.license),
                'Version $appVersion',
              ].join(' · '),
              style: texts.bodySmall,
            ),
          ),
        ],
      ),
    );
  }
}
