import '../lang.dart';

import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../sheet/title_sheet.dart';
import '../vod/models.dart';
import '../vod/watching.dart';
import '../xtream/client.dart';
import 'card_menu.dart';
import 'episode_row.dart';
import 'panes.dart';
import 'pressable.dart';
import 'rows.dart';
import 'title_actions.dart';
import 'title_page.dart';
import 'touch.dart';

/// Fiche d'une série : reprendre, ou choisir une saison puis un épisode.
class SeriesScreen extends StatefulWidget {
  const SeriesScreen({
    super.key,
    required this.series,
    required this.actions,
    this.tmdbId,
  });

  final VodTitle series;
  final TitleActions actions;
  final int? tmdbId;

  @override
  State<SeriesScreen> createState() => _SeriesScreenState();
}

class _SeriesScreenState extends State<SeriesScreen> {
  StreamSubscription<Map<String, Progress>>? _subscription;
  Map<String, Progress>? _progress;
  SeriesDetails? _details;
  String? _error;

  /// La saison choisie, sinon celle où l'on est rendu.
  int? _season;

  /// Le bouton de chaque saison.
  final _tabs = <int, FocusNode>{};

  @override
  void initState() {
    super.initState();
    _subscription = widget.actions.watching
        .of(widget.series)
        .listen((progress) => setState(() => _progress = progress));
    unawaited(_load());
  }

  @override
  void dispose() {
    unawaited(_subscription?.cancel());
    for (final tab in _tabs.values) {
      tab.dispose();
    }
    super.dispose();
  }

  /// La fiche déjà reçue tout de suite, puis la version à jour.
  Future<void> _load() async {
    setState(() => _error = null);
    final TitleActions(:client, :catalog) = widget.actions;
    final id = widget.series.id;
    final known = await catalog.seriesSheet(id);
    if (!mounted) return;
    if (known != null) setState(() => _details = known);
    try {
      final sheet = await client.seriesSheet(id);
      final details = SeriesDetails.fromJson(sheet);
      if (details.episodes.isEmpty) {
        throw XtreamException(
          tr(
            'Le serveur n’a envoyé aucun épisode.',
            'The server sent no episodes.',
          ),
        );
      }
      await catalog.saveSeriesSheet(id, sheet);
      if (mounted) setState(() => _details = details);
    } on XtreamException catch (e) {
      if (mounted && _details == null) setState(() => _error = e.message);
    }
  }

  void _play(Episode episode) =>
      widget.actions.play(context, VodItem(widget.series, episode));

  Future<void> _mark(Episode episode) async {
    final seen =
        _progress?[VodItem(widget.series, episode).key]?.finished ?? false;
    // Au doigt, la sélection est restée sur « Continuer » : en se refermant, le
    // menu la lui rendrait, et la page remonterait.
    if (touchOnly) FocusManager.instance.primaryFocus?.unfocus();
    final action = await episodeMenu(
      context,
      title: '${plainName(widget.series.name)} · ${episode.label}',
      seen: seen,
    );
    final episodes = _details?.episodes;
    if (action == null || episodes == null || !mounted) return;
    // On reste sur la saison qu'on regardait.
    setState(() => _season = episode.season);
    final watching = widget.actions.watching;
    final count = await switch (action) {
      EpisodeAction.seen => watching.markSeen(widget.series, episodes, episode),
      EpisodeAction.unseen => watching.markUnseen(
        widget.series,
        episodes,
        episode,
      ),
    };
    if (!mounted) return;
    final done = action == EpisodeAction.seen;
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(
        SnackBar(
          content: Text(
            count == 1
                ? tr(
                    'Épisode marqué ${done ? 'vu' : 'non vu'}.',
                    'Episode marked as ${done ? 'watched' : 'unwatched'}.',
                  )
                : tr(
                    '$count épisodes marqués ${done ? 'vus' : 'non vus'}.',
                    '$count episodes marked as ${done ? 'watched' : 'unwatched'}.',
                  ),
          ),
        ),
      );
  }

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
    final (details, progress) = (_details, _progress);
    final loaded = details != null && progress != null;
    final next = loaded ? _nextUp(details, progress) : null;
    final sample = details?.episodes.firstOrNull;
    return TitlePage(
      title: widget.series,
      actions: widget.actions,
      tmdbId: widget.tmdbId,
      info: details?.info,
      infoDone: details != null || _error != null,
      seasons: details?.seasons.where((s) => s > 0).length ?? 0,
      video: sample?.video,
      audio: sample?.audio,
      buttons: next == null
          ? const SizedBox(height: 48)
          : Wrap(
              spacing: 12,
              runSpacing: 10,
              children: [
                PlayButton(
                  label:
                      !progress!.values.any(
                        (p) => p.finished || p.position > Duration.zero,
                      )
                      ? tr('Commencer', 'Start')
                      : tr(
                          'Continuer : ${next.label}',
                          'Continue: ${next.label}',
                        ),
                  icon: Icons.play_arrow,
                  autofocus: true,
                  onPressed: () => _play(next),
                ),
                MyListButton(title: widget.series, list: widget.actions.myList),
              ],
            ),
      middle: (sheet) => next == null
          ? FirstLoad(
              message: tr(
                'Je cherche les épisodes.',
                'Looking for the episodes.',
              ),
              error: _error,
              onRetry: _load,
            )
          : _episodes(sheet, details!, progress!, next),
    );
  }

  Widget _episodes(
    TitleSheet? sheet,
    SeriesDetails details,
    Map<String, Progress> progress,
    Episode next,
  ) {
    final chosen = _season;
    final season = chosen != null && details.seasons.contains(chosen)
        ? chosen
        : next.season;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Reveal(
          onKeyEvent: LabeledRow.stay,
          // On arrive sur la saison montrée, pas sur celle d'en face.
          onEnter: () => _tabs[season]?.requestFocus(),
          child: SizedBox(
            height: 48,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: [
                for (final s in details.seasons)
                  _SeasonTab(
                    label: s == 0
                        ? tr('Épisodes spéciaux', 'Specials')
                        : tr('Saison $s', 'Season $s'),
                    selected: s == season,
                    focusNode: _tabs[s] ??= FocusNode(
                      debugLabel: tr('saison $s', 'season $s'),
                    ),
                    onPressed: () => setState(() => _season = s),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        EpisodeRow(
          key: ValueKey(season),
          series: widget.series,
          episodes: [
            for (final e in details.episodes)
              if (e.season == season) e,
          ],
          season: season,
          first: next.season == season ? next : null,
          progress: progress,
          sheet: sheet,
          sheets: widget.actions.sheets,
          fallback:
              sheet?.backdrop?.url('w500') ??
              details.info.backdrop ??
              widget.series.poster,
          onPlay: _play,
          onMark: (episode) => unawaited(_mark(episode)),
        ),
        Padding(
          padding: rowSide,
          child: Text(
            tr(
              '${touchOnly ? 'Garde le doigt' : 'Maintiens OK'} sur un épisode '
                  'pour le marquer vu, avec tous ceux d’avant.',
              '${touchOnly ? 'Touch and hold' : 'Hold OK on'} an episode to '
                  'mark it and all earlier ones as watched.',
            ),
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ),
      ],
    );
  }
}

class _SeasonTab extends StatelessWidget {
  const _SeasonTab({
    required this.label,
    required this.selected,
    required this.focusNode,
    required this.onPressed,
  });

  final String label;
  final bool selected;
  final FocusNode focusNode;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Pressable(
    onPressed: onPressed,
    focusNode: focusNode,
    builder: (context, focused) {
      final ThemeData(colorScheme: colors, textTheme: texts) = Theme.of(
        context,
      );
      return Container(
        margin: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
        padding: const EdgeInsets.symmetric(horizontal: 12),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: focused
              ? colors.onSurface
              : selected
              ? colors.primaryContainer
              : null,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Text(
          label,
          style: texts.titleMedium?.copyWith(
            color: focused
                ? colors.surface
                : selected
                ? colors.onPrimaryContainer
                : colors.onSurfaceVariant,
          ),
        ),
      );
    },
  );
}
