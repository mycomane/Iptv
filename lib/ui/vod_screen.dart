import '../lang.dart';

import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../vod/models.dart';
import '../vod/vod_sync.dart';
import '../vod/watching.dart';
import '../xtream/models.dart';
import 'focus_tile.dart';
import 'panes.dart';
import 'section.dart';
import 'poster_grid.dart';
import 'search_screen.dart';
import 'title_actions.dart';
import 'touch.dart';

/// Films ou séries : ce qu'on a commencé, puis les catégories en affiches.
class VodScreen extends StatefulWidget {
  const VodScreen({super.key, required this.sync, required this.actions});

  final VodSync sync;
  final TitleActions actions;

  @override
  State<VodScreen> createState() => _VodScreenState();
}

class _VodScreenState extends State<VodScreen> {
  late final TitleKind _kind = widget.sync.kind;
  late final _actions = widget.actions;
  final _continueFocus = FocusNode(debugLabel: 'continuer');
  StreamSubscription<List<Progress>>? _progress;
  List<Progress>? _started;
  List<LiveCategory> _categories = const [];
  DateTime? _shownList;

  /// `null` avec [_opened] : « Continuer à regarder ».
  LiveCategory? _selected;
  bool _opened = false;
  List<VodTitle>? _titles;
  FocusNode? _openedFocus;

  @override
  void initState() {
    super.initState();
    widget.sync.addListener(_onSync);
    _actions.news.addListener(_onNews);
    _progress = _actions.watching.continuing(_kind).listen(_onProgress);
    unawaited(widget.sync.refreshIfOld());
    _onSync();
  }

  @override
  void dispose() {
    widget.sync.removeListener(_onSync);
    _actions.news.removeListener(_onNews);
    unawaited(_progress?.cancel());
    _continueFocus.dispose();
    super.dispose();
  }

  void _onNews() => setState(() {});

  void _onProgress(List<Progress> started) {
    final first = _started == null;
    setState(() => _started = started);
    if (first && started.isNotEmpty && !_opened) _openContinue();
    if (started.isEmpty && _opened && _selected == null) _close();
  }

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
      _opened = true;
      _titles = null;
      _openedFocus = FocusManager.instance.primaryFocus;
    });
    unawaited(_loadTitles(category));
    unawaited(_actions.watching.setHomeCategory(_kind, category.name));
  }

  void _openContinue() => setState(() {
    _selected = null;
    _opened = true;
    _openedFocus = _continueFocus;
  });

  void _close() => setState(() {
    _selected = null;
    _opened = false;
  });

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
  Widget build(BuildContext context) => SplitView(
    left: _leftPane(),
    right: _opened ? _rightPane : null,
    placeholder: tr('Choisis une catégorie.', 'Choose a category.'),
    leaveFromRight: _selected == null,
    onClose: _close,
  );

  Widget _leftPane() {
    final sync = widget.sync;
    final started = _started ?? const [];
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
          if (started.isNotEmpty)
            FocusTile(
              label: tr('Continuer à regarder', 'Continue watching'),
              leading: const Icon(Icons.play_circle),
              focusNode: _continueFocus,
              selected: _opened && _selected == null,
              onPressed: _openContinue,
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
                : ListView.builder(
                    itemCount: _categories.length,
                    itemBuilder: (_, i) => FocusTile(
                      label: _categories[i].name,
                      autofocus: i == 0 && !_opened,
                      selected: _categories[i].id == _selected?.id,
                      onPressed: () => _select(_categories[i]),
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _rightPane(VoidCallback? onBack) {
    final leading = onBack == null ? null : BackButton(onPressed: onBack);
    final selected = _selected;
    if (selected == null) {
      final started = _actions.news.first(_started ?? const []);
      return Pane(
        key: const ValueKey('continuer'),
        title: tr('Continuer à regarder', 'Continue watching'),
        leading: leading,
        body: PosterGrid(
          count: started.length,
          opened: _openedFocus,
          poster: (i) => _actions.started(context, started[i]),
        ),
      );
    }
    final titles = _titles;
    return Pane(
      key: ValueKey(selected.id),
      title: selected.name,
      leading: leading,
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
