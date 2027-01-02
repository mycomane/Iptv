import '../lang.dart';

import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../vod/models.dart';
import '../vod/my_list.dart';
import '../vod/vod_sync.dart';
import '../vod/watching.dart';
import '../xtream/models.dart';
import 'category_list.dart';
import 'panes.dart';
import 'poster_grid.dart';
import 'rows.dart';
import 'saved_titles_row.dart';
import 'search_screen.dart';
import 'section.dart';
import 'title_actions.dart';
import 'touch.dart';
import 'trend_rows.dart';

/// Films ou séries : les tendances, ce qu'on a commencé, Ma liste, puis les
/// catégories en affiches.
class VodScreen extends StatefulWidget {
  const VodScreen({
    super.key,
    required this.sync,
    required this.actions,
    required this.started,
    required this.saved,
  });

  final VodSync sync;
  final TitleActions actions;

  /// Ce que l'accueil sait déjà, pour que l'écran s'ouvre complet.
  final List<Progress> started;
  final List<SavedTitle> saved;

  @override
  State<VodScreen> createState() => _VodScreenState();
}

class _VodScreenState extends State<VodScreen> {
  late final TitleKind _kind = widget.sync.kind;
  late final _actions = widget.actions;
  final _featuredFocus = FocusNode(debugLabel: 'en vedette');
  final _scroll = KeptScroll();
  late final List<StreamSubscription<Object?>> _watched;
  late List<Progress> _started = widget.started;
  late List<SavedTitle> _saved = widget.saved;
  List<LiveCategory> _categories = const [];
  DateTime? _shownList;

  LiveCategory? _selected;
  List<VodTitle>? _titles;
  FocusNode? _openedFocus;

  @override
  void initState() {
    super.initState();
    widget.sync.addListener(_onSync);
    _actions.news.addListener(_redraw);
    _actions.trends.addListener(_redraw);
    _watched = [
      _actions.watching
          .continuing(_kind)
          .listen((started) => setState(() => _started = started)),
      _actions.myList
          .of(_kind)
          .listen((saved) => setState(() => _saved = saved)),
    ];
    unawaited(widget.sync.refreshIfOld());
    _onSync();
  }

  @override
  void dispose() {
    widget.sync.removeListener(_onSync);
    _actions.news.removeListener(_redraw);
    _actions.trends.removeListener(_redraw);
    for (final subscription in _watched) {
      unawaited(subscription.cancel());
    }
    _scroll.dispose();
    _featuredFocus.dispose();
    super.dispose();
  }

  void _redraw() => setState(() {});

  /// Quelque chose à montrer avant les catégories.
  bool get _hasFeatured =>
      _actions.trends.shows(_kind) ||
      _started.isNotEmpty ||
      _saved.isNotEmpty;

  /// Une nouvelle liste est arrivée : on relit ce qui est affiché.
  void _onSync() {
    setState(() {});
    final at = widget.sync.refreshedAt;
    if (at == null || at == _shownList) return;
    _shownList = at;
    unawaited(_loadCategories());
  }

  Future<void> _loadCategories() async {
    final categories = await _actions.catalog.categories(_kind);
    if (!mounted) return;
    setState(() => _categories = categories);
    if (_selected case final selected?) await _loadTitles(selected);
  }

  Future<void> _loadTitles(LiveCategory category) async {
    final titles = await _actions.catalog.titles(_kind, category);
    if (!mounted || _selected?.id != category.id) return;
    setState(() => _titles = titles);
  }

  void _select(LiveCategory category) {
    setState(() {
      _selected = category;
      _titles = null;
      _openedFocus = FocusManager.instance.primaryFocus;
    });
    unawaited(_loadTitles(category));
    unawaited(_actions.watching.setHomeCategory(_kind, category.name));
  }

  void _close() => setState(() => _selected = null);

  void _push(Widget screen) => unawaited(
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => screen)),
  );

  void _search() => _push(
    SearchScreen<VodTitle>(
      hint: _kind == TitleKind.movie
          ? tr('Chercher un film', 'Search movies')
          : tr('Chercher une série', 'Search series'),
      example: tr(
        'Écris un ou deux mots du titre.',
        'Type a word or two of the title.',
      ),
      search: (text) => _actions.catalog.search(_kind, text),
      results: (found) => PosterGrid(
        count: found.length,
        autofocus: false,
        poster: (i) => _actions.poster(context, found[i]),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final wide = SplitView.isWide(context);
    final selected = _selected;
    return SplitView(
      left: _leftPane(wide),
      right: selected != null
          ? (onBack) => _titlesPane(selected, onBack)
          : wide && _hasFeatured
          ? (_) => _featuredPane()
          : null,
      placeholder: tr('Choisis une catégorie.', 'Choose a category.'),
      leaveFromRight: selected == null,
      onClose: _close,
    );
  }

  Widget _leftPane(bool wide) {
    final sync = widget.sync;
    return Pane(
      title: _kind == TitleKind.movie
          ? tr('Films', 'Movies')
          : tr('Séries', 'Series'),
      section: Section.of(_kind),
      leading: const ScreenBack(),
      status: _status(),
      actions: [
        HeaderAction(Icons.search, tr('Chercher', 'Search'), _search),
        HeaderAction(
          Icons.refresh,
          tr('Mettre la liste à jour', 'Update the list'),
          sync.refresh,
        ),
      ],
      body: Column(
        children: [
          if (wide && _hasFeatured)
            FeaturedTile(
              focusNode: _featuredFocus,
              selected: _selected == null,
              onPressed: _close,
            ),
          Expanded(
            child: sync.refreshedAt == null
                ? sync.ready
                      ? FirstLoad(
                          message: tr(
                            'Je copie la liste sur cet appareil. Elle est '
                                'grosse : compte une minute ou deux, seulement '
                                'la première fois.',
                            'Copying the list to this device. It’s big: allow a minute or two, only the first time.',
                          ),
                          error: sync.error,
                          onRetry: sync.refresh,
                        )
                      : const SizedBox.shrink()
                : CategoryList(
                    controller: _scroll,
                    // Sur un téléphone, tout se suit dans la même page.
                    featured: !wide && _hasFeatured ? _featured() : null,
                    categories: _categories,
                    selected: _selected,
                    autofocus: !_hasFeatured,
                    onPressed: _select,
                  ),
          ),
        ],
      ),
    );
  }

  /// Tendances, continuer à regarder, Ma liste.
  Widget _featured({FocusNode? opened}) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      TrendRows(actions: _actions, kinds: [_kind], opened: opened),
      if (_started.isNotEmpty)
        PosterRow(
          title: tr('Continuer à regarder', 'Continue watching'),
          posters: [
            for (final p in _actions.news.first(_started))
              (p.item.groupKey, _actions.started(context, p)),
          ],
          opened: opened,
        ),
      if (_saved.isNotEmpty)
        SavedTitlesRow(
          title: tr('Ma liste', 'My List'),
          saved: _saved,
          actions: _actions,
          opened: opened,
        ),
    ],
  );

  Widget _featuredPane() => RowScreen(
    child: SingleChildScrollView(
      key: const ValueKey('en vedette'),
      padding: const EdgeInsets.only(bottom: 24),
      child: _featured(opened: _featuredFocus),
    ),
  );

  Widget _titlesPane(LiveCategory selected, VoidCallback? onBack) {
    final titles = _titles;
    return Pane(
      key: ValueKey(selected.id),
      title: selected.name,
      leading: onBack == null ? null : BackButton(onPressed: onBack),
      body: titles == null
          ? const SizedBox.shrink()
          : PosterGrid(
              count: titles.length,
              opened: _openedFocus,
              poster: (i) => _actions.poster(context, titles[i]),
            ),
    );
  }

  String? _status() {
    final sync = widget.sync;
    final last = sync.refreshedAt;
    if (last == null) return null;
    if (sync.refreshing) {
      return tr('Mise à jour de la liste…', 'Updating the list…');
    }
    if (sync.error case final error?) {
      return tr('Ancienne liste. $error', 'Old list. $error');
    }
    final noun = _kind == TitleKind.movie
        ? tr('films', 'movies')
        : tr('séries', 'series');
    return '${grouped(sync.count)} $noun · ${ageOf(last)}';
  }
}
