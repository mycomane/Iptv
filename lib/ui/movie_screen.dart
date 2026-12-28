import '../lang.dart';

import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../vod/models.dart';
import '../vod/watching.dart';
import 'film_screen.dart';
import 'title_actions.dart';
import 'title_page.dart';

/// Fiche d'un film. On peut lancer la lecture sans attendre le résumé.
class MovieScreen extends StatefulWidget {
  const MovieScreen({
    super.key,
    required this.movie,
    required this.actions,
    this.tmdbId,
  });

  final VodTitle movie;
  final TitleActions actions;
  final int? tmdbId;

  @override
  State<MovieScreen> createState() => _MovieScreenState();
}

class _MovieScreenState extends State<MovieScreen> {
  late final _item = VodItem(widget.movie);
  late final _progress = widget.actions.watching.of(widget.movie);
  TitleInfo? _info;
  bool _done = false;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    TitleInfo? info;
    try {
      info = await widget.actions.client.movieInfo(widget.movie.id);
    } on Exception {
      // Pas de résumé : le film se joue quand même.
    }
    if (!mounted) return;
    setState(() {
      _info = info;
      _done = true;
    });
  }

  void _play({bool fromStart = false}) =>
      widget.actions.play(context, _item, fromStart: fromStart);

  @override
  Widget build(BuildContext context) => TitlePage(
    title: widget.movie,
    actions: widget.actions,
    tmdbId: widget.tmdbId,
    info: _info,
    infoDone: _done,
    video: _info?.video,
    audio: _info?.audio,
    buttons: StreamBuilder(
      stream: _progress,
      builder: (_, snapshot) {
        final progress = snapshot.data;
        if (progress == null) return const SizedBox(height: 48);
        final at = progress[_item.key]?.resumeAt ?? Duration.zero;
        final resuming = at > Duration.zero;
        return Wrap(
          spacing: 12,
          runSpacing: 10,
          children: [
            PlayButton(
              label: resuming
                  ? tr('Reprendre à ${clock(at)}', 'Resume at ${clock(at)}')
                  : tr('Lire', 'Play'),
              icon: Icons.play_arrow,
              autofocus: true,
              onPressed: _play,
            ),
            if (resuming)
              PlayButton(
                label: tr('Revoir du début', 'Start over'),
                icon: Icons.replay,
                primary: false,
                onPressed: () => _play(fromStart: true),
              ),
            MyListButton(title: widget.movie, list: widget.actions.myList),
          ],
        );
      },
    ),
  );
}
