import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../vod/models.dart';
import '../vod/vod_catalog.dart';
import '../vod/watching.dart';
import '../xtream/client.dart';
import 'film_screen.dart';
import 'focus_tile.dart';
import 'panes.dart';

/// Fiche d'une série : reprendre, ou choisir une saison puis un épisode.
class SeriesScreen extends StatefulWidget {
  const SeriesScreen({
    super.key,
    required this.series,
    required this.client,
    required this.catalog,
    required this.watching,
  });

  final VodTitle series;
  final XtreamClient client;
  final VodCatalog catalog;
  final Watching watching;

  @override
  State<SeriesScreen> createState() => _SeriesScreenState();
}

class _SeriesScreenState extends State<SeriesScreen> {
  StreamSubscription<Map<String, Progress>>? _subscription;
  Map<String, Progress>? _progress;
  SeriesDetails? _details;
  String? _error;
  int? _season;
  FocusNode? _openedFocus;

  @override
  void initState() {
    super.initState();
    _subscription = widget.watching
        .of(widget.series)
        .listen((progress) => setState(() => _progress = progress));
    unawaited(_load());
  }

  @override
  void dispose() {
    unawaited(_subscription?.cancel());
    super.dispose();
  }

  /// La fiche déjà reçue tout de suite, puis la version à jour.
  Future<void> _load() async {
    setState(() => _error = null);
    final id = widget.series.id;
    final known = await widget.catalog.seriesSheet(id);
    if (!mounted) return;
    if (known != null) setState(() => _details = known);
    try {
      final sheet = await widget.client.seriesSheet(id);
      final details = SeriesDetails.fromJson(sheet);
      if (details.episodes.isEmpty) {
        throw const XtreamException('Le serveur n’a envoyé aucun épisode.');
      }
      await widget.catalog.saveSeriesSheet(id, sheet);
      if (mounted) setState(() => _details = details);
    } on XtreamException catch (e) {
      if (mounted && _details == null) setState(() => _error = e.message);
    }
  }

  void _play(Episode episode) => unawaited(
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => FilmScreen(
          item: VodItem(widget.series, episode),
          client: widget.client,
          catalog: widget.catalog,
          watching: widget.watching,
        ),
      ),
    ),
  );

  /// Dernier épisode commencé, ou celui qui suit le dernier terminé.
  Episode? _nextUp(SeriesDetails details, Map<String, Progress> progress) {
    final last = progress.values.firstOrNull;
    final at = last?.item.episode;
    if (last == null || at == null) return details.episodes.firstOrNull;
    return (last.finished ? null : details.find(at.season, at.number)) ??
        details.after(at.season, at.number) ??
        details.episodes.firstOrNull;
  }

  @override
  Widget build(BuildContext context) {
    final season = _season;
    return SplitView(
      left: _leftPane(),
      right: season == null
          ? null
          : (onBack) => BackToOpened(
              opened: _openedFocus,
              child: _episodes(season, onBack),
            ),
      placeholder: _details == null ? '' : 'Choisis une saison.',
      onClose: () => setState(() => _season = null),
    );
  }

  Widget _leftPane() {
    final (details, progress) = (_details, _progress);
    final loaded = details != null && progress != null;
    final next = loaded ? _nextUp(details, progress) : null;
    final plot = details?.plot;
    return Pane(
      title: widget.series.name,
      status: widget.series.year,
      leading: const BackButton(),
      body: !loaded
          ? FirstLoad(
              message: 'Je cherche les épisodes.',
              error: _error,
              onRetry: _load,
            )
          : ListView(
              children: [
                if (next != null)
                  FocusTile(
                    label: progress.isEmpty
                        ? 'Commencer'
                        : 'Continuer : ${next.label}',
                    leading: const Icon(Icons.play_arrow),
                    autofocus: true,
                    onPressed: () => _play(next),
                  ),
                for (final season in details.seasons)
                  FocusTile(
                    label: season == 0 ? 'Épisodes spéciaux' : 'Saison $season',
                    selected: season == _season,
                    onPressed: () => setState(() {
                      _season = season;
                      _openedFocus = FocusManager.instance.primaryFocus;
                    }),
                  ),
                if (plot != null)
                  Padding(padding: const EdgeInsets.all(20), child: Text(plot)),
              ],
            ),
    );
  }

  Widget _episodes(int season, VoidCallback? onBack) {
    final episodes = [
      for (final e in _details!.episodes)
        if (e.season == season) e,
    ];
    return Pane(
      key: ValueKey(season),
      title: season == 0 ? 'Épisodes spéciaux' : 'Saison $season',
      leading: onBack == null ? null : BackButton(onPressed: onBack),
      body: ListView.builder(
        itemCount: episodes.length,
        itemBuilder: (_, i) => _tile(episodes[i], first: i == 0),
      ),
    );
  }

  Widget _tile(Episode episode, {required bool first}) {
    final progress = _progress?[VodItem(widget.series, episode).key];
    final started = progress != null && progress.resumeAt > Duration.zero;
    final duration = episode.duration;
    return FocusTile(
      label: '${episode.number}. ${episode.title ?? 'Épisode'}',
      subtitle: started
          ? 'Reste ${spoken(progress.duration - progress.position)}'
          : progress?.finished ?? false
          ? 'Vu'
          : duration == null
          ? null
          : spoken(duration),
      trailing: progress?.finished ?? false
          ? const Icon(Icons.check)
          : started
          ? SizedBox.square(
              dimension: 22,
              child: CircularProgressIndicator(value: progress.share),
            )
          : null,
      autofocus: first,
      onPressed: () => _play(episode),
    );
  }
}
