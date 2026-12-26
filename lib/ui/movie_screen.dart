import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../vod/models.dart';
import '../vod/vod_catalog.dart';
import '../vod/watching.dart';
import '../xtream/client.dart';
import 'film_screen.dart';
import 'focus_tile.dart';
import 'poster_grid.dart';

/// Fiche d'un film. On peut lancer la lecture sans attendre le résumé.
class MovieScreen extends StatefulWidget {
  const MovieScreen({
    super.key,
    required this.movie,
    required this.client,
    required this.catalog,
    required this.watching,
  });

  final VodTitle movie;
  final XtreamClient client;
  final VodCatalog catalog;
  final Watching watching;

  @override
  State<MovieScreen> createState() => _MovieScreenState();
}

class _MovieScreenState extends State<MovieScreen> {
  late final _item = VodItem(widget.movie);
  late final _progress = widget.watching.of(widget.movie);
  MovieDetails? _details;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    try {
      final details = await widget.client.movieDetails(widget.movie.id);
      if (mounted) setState(() => _details = details);
    } on Exception {
      // Pas de résumé : le film se joue quand même.
    }
  }

  void _play({bool fromStart = false}) => unawaited(
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => FilmScreen(
          item: _item,
          client: widget.client,
          catalog: widget.catalog,
          watching: widget.watching,
          fromStart: fromStart,
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final texts = Theme.of(context).textTheme;
    final movie = widget.movie;
    final wide = MediaQuery.sizeOf(context).width >= 600;
    final facts = [
      ?movie.year,
      ?_details?.genre,
      if (_details?.duration case final duration?) spoken(duration),
    ];
    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(8, 16, wide ? 32 : 8, 32),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const BackButton(),
              // Sur l'iPhone, la place va au texte.
              if (wide)
                SizedBox(
                  width: MediaQuery.sizeOf(context).width * 0.22,
                  child: AspectRatio(
                    aspectRatio: 2 / 3,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: PosterImage(movie.poster, title: movie.name),
                    ),
                  ),
                ),
              if (wide) const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: 8,
                        children: [
                          Text(movie.name, style: texts.headlineMedium),
                          if (facts.isNotEmpty) Text(facts.join(' · ')),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    StreamBuilder(
                      stream: _progress,
                      builder: (_, snapshot) {
                        final progress = snapshot.data;
                        if (progress == null) return const SizedBox(height: 56);
                        final at =
                            progress[_item.key]?.resumeAt ?? Duration.zero;
                        final resuming = at > Duration.zero;
                        return Column(
                          children: [
                            FocusTile(
                              label: resuming
                                  ? 'Reprendre à ${clock(at)}'
                                  : 'Lire',
                              leading: const Icon(Icons.play_arrow),
                              autofocus: true,
                              onPressed: _play,
                            ),
                            if (resuming)
                              FocusTile(
                                label: 'Revoir du début',
                                leading: const Icon(Icons.replay),
                                onPressed: () => _play(fromStart: true),
                              ),
                          ],
                        );
                      },
                    ),
                    if (_details?.plot case final plot?)
                      Padding(
                        padding: const EdgeInsets.all(16),
                        child: Text(plot, style: texts.bodyLarge),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
