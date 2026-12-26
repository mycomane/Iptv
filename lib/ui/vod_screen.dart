import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../vod/models.dart';
import '../vod/vod_catalog.dart';
import '../vod/vod_sync.dart';
import '../vod/watching.dart';
import '../xtream/client.dart';
import '../xtream/models.dart';
import 'film_screen.dart';
import 'focus_tile.dart';
import 'movie_screen.dart';
import 'panes.dart';
import 'poster_grid.dart';
import 'search_screen.dart';
import 'series_screen.dart';

/// Films ou séries : ce qu'on a commencé, puis les catégories en affiches.
class VodScreen extends StatefulWidget {
  const VodScreen({
    super.key,
    required this.sync,
    required this.client,
    required this.catalog,
    required this.watching,
  });

  final VodSync sync;
  final XtreamClient client;
  final VodCatalog catalog;
  final Watching watching;

  @override
  State<VodScreen> createState() => _VodScreenState();
}

class _VodScreenState extends State<VodScreen> {
  late final TitleKind _kind = widget.sync.kind;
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
    _progress = widget.watching.continuing(_kind).listen(_onProgress);
    unawaited(widget.sync.refreshIfOld());
    _onSync();
  }

  @override
  void dispose() {
    widget.sync.removeListener(_onSync);
    unawaited(_progress?.cancel());
    _continueFocus.dispose();
    super.dispose();
  }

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
    final categories = await widget.catalog.categories(_kind);
    if (!mounted) return;
    setState(() => _categories = categories);
    if (_selected case final selected?) await _loadTitles(selected);
  }

  Future<void> _loadTitles(LiveCategory category) async {
    final titles = await widget.catalog.titles(_kind, category);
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

  void _openTitle(VodTitle title) => _push(
    title.kind == TitleKind.movie
        ? MovieScreen(
            movie: title,
            client: widget.client,
            catalog: widget.catalog,
            watching: widget.watching,
          )
        : SeriesScreen(
            series: title,
            client: widget.client,
            catalog: widget.catalog,
            watching: widget.watching,
          ),
  );

  /// Un clic, et ça joue. Si le fournisseur a changé, les numéros aussi : on
  /// passe par la fiche du titre retrouvé.
  Future<void> _resume(Progress progress) async {
    final title = await widget.watching.locate(progress);
    if (!mounted) return;
    if (title == null) {
      _tell(
        '« ${progress.item.title.name} » est introuvable chez ce '
        'fournisseur.',
      );
    } else if (identical(title, progress.item.title) && !progress.finished) {
      _push(
        FilmScreen(
          item: progress.item,
          client: widget.client,
          catalog: widget.catalog,
          watching: widget.watching,
        ),
      );
    } else {
      _openTitle(title);
    }
  }

  void _forget(Progress progress) {
    unawaited(widget.watching.remove(progress.item));
    _tell('${progress.item.title.name} : retiré de la liste.');
  }

  void _tell(String message) => ScaffoldMessenger.of(context)
    ..clearSnackBars()
    ..showSnackBar(SnackBar(content: Text(message)));

  void _search() => _push(
    SearchScreen<VodTitle>(
      hint: _kind == TitleKind.movie
          ? 'Chercher un film'
          : 'Chercher une série',
      example: 'Écris un ou deux mots du titre.',
      search: (text) => widget.catalog.search(_kind, text),
      results: (found) => PosterGrid(
        count: found.length,
        autofocus: false,
        poster: (i) => _poster(found[i]),
      ),
    ),
  );

  Poster _poster(VodTitle title) => (
    title: title.name,
    subtitle: title.year,
    image: title.poster,
    progress: null,
    onPressed: () => _openTitle(title),
    onLongPress: null,
  );

  Poster _startedPoster(Progress progress) {
    final left = progress.duration - progress.position;
    final episode = progress.item.episode?.label;
    final rest = progress.duration > Duration.zero && !progress.finished
        ? 'Reste ${spoken(left)}'
        : null;
    return (
      title: progress.item.title.name,
      subtitle: [?episode, ?rest].join(' · '),
      image: progress.item.title.poster,
      progress: rest == null ? null : progress.share,
      onPressed: () => unawaited(_resume(progress)),
      onLongPress: () => _forget(progress),
    );
  }

  @override
  Widget build(BuildContext context) => SplitView(
    left: _leftPane(),
    right: _opened ? _rightPane : null,
    placeholder: 'Choisis une catégorie.',
    leaveFromRight: _selected == null,
    onClose: _close,
  );

  Widget _leftPane() {
    final sync = widget.sync;
    final started = _started ?? const [];
    return Pane(
      title: _kind == TitleKind.movie ? 'Films' : 'Séries',
      status: _status(),
      actions: [
        HeaderAction(Icons.search, 'Chercher', _search),
        HeaderAction(Icons.refresh, 'Mettre la liste à jour', sync.refresh),
      ],
      body: Column(
        children: [
          if (started.isNotEmpty)
            FocusTile(
              label: 'Continuer à regarder',
              leading: const Icon(Icons.play_circle),
              focusNode: _continueFocus,
              selected: _opened && _selected == null,
              onPressed: _openContinue,
            ),
          Expanded(
            child: sync.refreshedAt == null
                ? sync.ready
                      ? FirstLoad(
                          message:
                              'Je copie la liste sur cet appareil. Elle est '
                              'grosse : compte une minute ou deux, seulement '
                              'la première fois.',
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
      final started = _started ?? const [];
      return Pane(
        key: const ValueKey('continuer'),
        title: 'Continuer à regarder',
        leading: leading,
        body: PosterGrid(
          count: started.length,
          opened: _openedFocus,
          poster: (i) => _startedPoster(started[i]),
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
              poster: (i) => _poster(titles[i]),
            ),
    );
  }

  String? _status() {
    final sync = widget.sync;
    final last = sync.refreshedAt;
    if (last == null) return null;
    if (sync.refreshing) return 'Mise à jour de la liste…';
    if (sync.error case final error?) return 'Ancienne liste. $error';
    final noun = _kind == TitleKind.movie ? 'films' : 'séries';
    return '${grouped(sync.count)} $noun · ${ageOf(last)}';
  }
}
