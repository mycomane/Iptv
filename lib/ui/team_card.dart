import '../lang.dart';

import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../catalog/catalog.dart';
import '../favorites/favorites.dart';
import '../favorites/now_playing.dart';
import '../team/team.dart';
import '../xtream/client.dart';
import 'channel_tile.dart';
import 'focus_tile.dart';
import 'form_page.dart';
import 'hockey_card.dart';
import 'touch.dart';

/// La prochaine émission où joue l'équipe favorite. Un clic ouvre la chaîne à
/// partir de 30 minutes avant.
class TeamCard extends StatelessWidget {
  const TeamCard({
    super.key,
    required this.team,
    required this.nowPlaying,
    required this.catalog,
    required this.client,
    required this.favorites,
  });

  final Team team;
  final NowPlaying nowPlaying;
  final Catalog catalog;
  final XtreamClient client;
  final Favorites favorites;

  static const _soon = Duration(minutes: 30);

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: nowPlaying,
    builder: (context, _) {
      final now = DateTime.now();
      final found = nowPlaying.next(team.isIn);
      final channel = found == null
          ? null
          : favorites.items
                .where((f) => f.channel.streamId == found.streamId)
                .firstOrNull
                ?.channel;
      final near =
          found != null && !now.isBefore(found.program.start.subtract(_soon));
      return ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: FocusTile(
          label: channel == null ? team.name! : found!.program.title,
          subtitle: channel == null
              ? tr(
                  'Rien d’annoncé pour l’instant sur les chaînes de Ma liste',
                  'Nothing scheduled right now on the channels in My List',
                )
              : '${_when(found!.program.start, now)} · ${channel.name}',
          leading: const Icon(Icons.sports, size: 32),
          trailing: near && channel != null
              ? const Icon(Icons.play_arrow)
              : null,
          selected: near && channel != null,
          onPressed: () => near && channel != null
              ? unawaited(
                  playChannel(context, channel, client, catalog, favorites),
                )
              : unawaited(_edit(context)),
          onLongPress: () => unawaited(_edit(context)),
        ),
      );
    },
  );

  Future<void> _edit(BuildContext context) => Navigator.of(context)
      .push(MaterialPageRoute<void>(builder: (_) => TeamScreen(team: team)));

  static String _when(DateTime start, DateTime now) {
    if (!now.isBefore(start)) return tr('En cours', 'On now');
    final left = start.difference(now);
    return left <= _soon
        ? tr(
            'Dans ${(left.inSeconds / 60).ceil()} min',
            'In ${(left.inSeconds / 60).ceil()} min',
          )
        : whenStarts(start, now);
  }
}

/// Le nom de l'équipe à surveiller.
class TeamScreen extends StatefulWidget {
  const TeamScreen({super.key, required this.team});

  final Team team;

  @override
  State<TeamScreen> createState() => _TeamScreenState();
}

class _TeamScreenState extends State<TeamScreen> {
  late final _name = TextEditingController(text: widget.team.name);

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _choose(String text) async {
    unawaited(widget.team.choose(text));
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) => FormPage(
    title: tr('Équipe favorite', 'Favorite team'),
    children: [
      Text(
        tr(
          'Écris le nom de ton équipe comme dans le guide télé. L’accueil '
              'montrera son prochain match, s’il est au guide d’une chaîne de Ma '
              'liste.',
          'Type your team’s name as it appears in the TV guide. The home screen will show its next game, if it’s in the guide of a channel in My List.',
        ),
      ),
      TextField(
        controller: _name,
        autocorrect: false,
        textInputAction: TextInputAction.done,
        onSubmitted: _choose,
        decoration: InputDecoration(
          labelText: tr('Nom de l’équipe', 'Team name'),
          border: OutlineInputBorder(),
        ),
      ),
      FilledButton(
        autofocus: !touchOnly,
        onPressed: () => _choose(_name.text),
        child: Text(tr('Enregistrer', 'Save')),
      ),
      if (widget.team.name != null)
        TextButton(
          onPressed: () => _choose(''),
          child: Text(tr('Ne plus suivre d’équipe', 'Stop following a team')),
        ),
    ],
  );
}
