import '../lang.dart';

import 'dart:async';
import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../sheet/title_sheet.dart';
import '../sheet/title_sheets.dart';
import '../vod/models.dart';
import '../vod/watching.dart';
import 'film_screen.dart';
import 'pressable.dart';
import 'rows.dart';
import 'title_page.dart';

/// Les épisodes d'une saison, en cartes illustrées.
class EpisodeRow extends StatefulWidget {
  const EpisodeRow({
    super.key,
    required this.series,
    required this.season,
    required this.episodes,
    required this.first,
    required this.progress,
    required this.sheet,
    required this.sheets,
    required this.fallback,
    required this.onPlay,
    required this.onMark,
  });

  final VodTitle series;
  final int season;
  final List<Episode> episodes;

  /// Celui sur lequel la rangée s'ouvre.
  final Episode? first;
  final Map<String, Progress> progress;
  final TitleSheet? sheet;
  final TitleSheets sheets;

  /// Image d'un épisode qui n'en a pas.
  final String? fallback;
  final void Function(Episode episode) onPlay;

  /// Appui long : le marquer vu, ou non vu.
  final void Function(Episode episode) onMark;

  @override
  State<EpisodeRow> createState() => _EpisodeRowState();
}

class _EpisodeRowState extends State<EpisodeRow> {
  static const _width = 250.0;
  static const _gap = 14.0;
  static const _height = _width * 9 / 16 + 132;

  late final _scroll = ScrollController(
    initialScrollOffset:
        max(0, widget.episodes.indexWhere((e) => e.id == widget.first?.id)) *
        (_width + _gap),
  );

  /// Un par épisode : la sélection reste en place quand on en marque un.
  final _focus = <int, FocusNode>{};
  bool _entered = false;
  Map<int, EpisodeSheet> _known = const {};
  int? _asked;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  @override
  void didUpdateWidget(EpisodeRow old) {
    super.didUpdateWidget(old);
    unawaited(_load());
  }

  @override
  void dispose() {
    _scroll.dispose();
    for (final node in _focus.values) {
      node.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    final series = widget.sheet?.id;
    if (series == null || series == _asked) return;
    _asked = series;
    final known = await widget.sheets.season(series, widget.season);
    if (mounted) setState(() => _known = known);
  }

  @override
  Widget build(BuildContext context) => Reveal(
    onKeyEvent: LabeledRow.stay,
    onEnter: () {
      if (_entered) return;
      _entered = true;
      // Au doigt, on a peut-être déjà fait défiler la rangée ailleurs.
      final node = _focus[widget.first?.id];
      if (node?.context != null) node!.requestFocus();
    },
    child: SizedBox(
      height: _height,
      child: ListView.separated(
        controller: _scroll,
        scrollDirection: Axis.horizontal,
        padding: rowSide,
        itemCount: widget.episodes.length,
        separatorBuilder: (_, _) => const SizedBox(width: _gap),
        itemBuilder: (_, i) =>
            SizedBox(width: _width, child: _card(widget.episodes[i])),
      ),
    ),
  );

  Widget _card(Episode episode) {
    final sheet = _known[episode.number];
    final progress = widget.progress[VodItem(widget.series, episode).key];
    final finished = progress?.finished ?? false;
    final started = progress != null && progress.resumeAt > Duration.zero;
    final duration = sheet?.duration ?? episode.duration;
    final name = sheet?.name ?? episode.title ?? tr('Épisode', 'Episode');
    final plot = sheet?.plot ?? episode.plot;
    final state = started
        ? tr(
            'Reste ${spoken(progress.duration - progress.position)}',
            '${spoken(progress.duration - progress.position)} left',
          )
        : finished
        ? tr('Vu', 'Watched')
        : duration == null
        ? null
        : spoken(duration);
    return Pressable(
      focusNode: _focus[episode.id] ??= FocusNode(
        debugLabel: 'épisode ${episode.number}',
      ),
      onPressed: () => widget.onPlay(episode),
      onLongPress: () => widget.onMark(episode),
      builder: (context, focused) {
        final ThemeData(colorScheme: colors, textTheme: texts) = Theme.of(
          context,
        );
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AspectRatio(
              aspectRatio: 16 / 9,
              child: FocusFrame(
                focused,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    if (sheet?.still?.url('w500') ??
                            episode.image ??
                            widget.fallback
                        case final image?)
                      FadedImage(image),
                    Center(
                      child: Icon(
                        finished ? Icons.check_circle : Icons.play_circle,
                        size: 44,
                        color: Colors.white70,
                        shadows: const [Shadow(blurRadius: 12)],
                      ),
                    ),
                    if (started)
                      Align(
                        alignment: Alignment.bottomCenter,
                        child: Padding(
                          padding: const EdgeInsets.all(8),
                          child: LinearProgressIndicator(
                            value: progress.share,
                            minHeight: 5,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              '${episode.number}. $name',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: texts.titleSmall,
            ),
            if (state != null)
              Text(
                state,
                style: texts.bodySmall?.copyWith(
                  color: started ? colors.primary : colors.onSurfaceVariant,
                ),
              ),
            if (plot != null)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(
                  plot,
                  maxLines: 4,
                  overflow: TextOverflow.ellipsis,
                  style: texts.bodySmall?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}
