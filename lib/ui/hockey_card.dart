import '../lang.dart';

import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../catalog/catalog.dart';
import '../favorites/favorites.dart';
import '../hockey/game.dart';
import '../hockey/hockey.dart';
import '../xtream/client.dart';
import '../xtream/models.dart';
import 'channel_tile.dart';
import 'focus_tile.dart';
import 'search_screen.dart';

/// Le prochain match du Canadien. À l'heure du match, un clic l'ouvre; un appui
/// long change la chaîne.
class HockeyCard extends StatelessWidget {
  const HockeyCard({
    super.key,
    required this.hockey,
    required this.game,
    required this.catalog,
    required this.client,
    required this.favorites,
  });

  final Hockey hockey;
  final Game game;
  final Catalog catalog;
  final XtreamClient client;
  final Favorites favorites;

  String get _where => game.networks.isEmpty
      ? 'diffuseur à venir'
      : game.networks.map(networkName).join(', ');

  @override
  Widget build(BuildContext context) {
    final near = game.isNear(hockey.now);
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 560),
      child: FocusTile(
        label: game.atHome
            ? 'Canadien – ${game.opponent}'
            : '${game.opponent} – Canadien',
        subtitle: '${whenOf(game, hockey.now)} · $_where',
        leading: const Icon(Icons.sports_hockey, size: 32),
        trailing: near ? const Icon(Icons.play_arrow) : null,
        selected: near,
        onPressed: () => near
            ? unawaited(_open(context))
            : _tell(
                context,
                '${whenOf(game, hockey.now)} · $_where. Le match s’ouvrira '
                'd’ici, à partir de 30 minutes avant.',
              ),
        onLongPress: () => unawaited(_choose(context)),
      ),
    );
  }

  Future<void> _open(BuildContext context) async {
    final channel = await hockey.channelFor(game, catalog, favorites);
    if (!context.mounted) return;
    if (channel == null) return _choose(context);
    unawaited(playChannel(context, channel, client, catalog, favorites));
  }

  /// La chaîne choisie sera reprise aux prochains matchs du même diffuseur.
  Future<void> _choose(BuildContext context) async {
    if (game.networks.isEmpty) {
      return _tell(context, 'Le diffuseur de ce match n’est pas encore connu.');
    }
    final channel = await Navigator.of(context).push(
      MaterialPageRoute<LiveChannel>(
        builder: (_) => ChannelSearchScreen(
          catalog: catalog,
          client: client,
          favorites: favorites,
          replacing: networkName(game.networks.first),
        ),
      ),
    );
    if (channel == null) return;
    await hockey.choose(game, channel);
    if (!context.mounted) return;
    if (game.isNear(hockey.now)) {
      unawaited(playChannel(context, channel, client, catalog, favorites));
    } else {
      _tell(
        context,
        '${networkName(game.networks.first)} s’ouvrira sur ${channel.name}.',
      );
    }
  }

  static void _tell(BuildContext context, String message) =>
      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(SnackBar(content: Text(message)));
}

/// « En cours », « Dans 12 min », « Ce soir à 19 h », « Samedi 3 janvier à
/// 19 h 30 », à l'heure de l'appareil.
String whenOf(Game game, DateTime now) {
  if (game.isOn(now)) return tr('En cours', 'On now');
  if (game.isNear(now)) {
    return 'Dans ${(game.start.difference(now).inSeconds / 60).ceil()} min';
  }
  return whenStarts(game.start, now);
}

/// « Demain à 19 h 30 », à l'heure de l'appareil.
String whenStarts(DateTime at, DateTime now) {
  final start = at.toLocal();
  final today = now.toLocal();
  final days = DateTime.utc(
    start.year,
    start.month,
    start.day,
  ).difference(DateTime.utc(today.year, today.month, today.day)).inDays;
  final day = switch (days) {
    0 =>
      start.hour < 17 ? tr('Aujourd’hui', 'Today') : tr('Ce soir', 'Tonight'),
    1 => tr('Demain', 'Tomorrow'),
    _ => tr(
      '${_days[start.weekday - 1]} ${start.day == 1 ? '1er' : start.day} '
          '${_months[start.month - 1]}',
      '${_days[start.weekday - 1]}, ${_months[start.month - 1]} ${start.day}',
    ),
  };
  final minutes = '${start.minute}'.padLeft(2, '0');
  return tr(
    '$day à ${start.hour} h${start.minute == 0 ? '' : ' $minutes'}',
    '$day at ${(start.hour + 11) % 12 + 1}:$minutes '
        '${start.hour < 12 ? 'AM' : 'PM'}',
  );
}

List<String> get _days => [
  tr('Lundi', 'Monday'),
  tr('Mardi', 'Tuesday'),
  tr('Mercredi', 'Wednesday'),
  tr('Jeudi', 'Thursday'),
  tr('Vendredi', 'Friday'),
  tr('Samedi', 'Saturday'),
  tr('Dimanche', 'Sunday'), //
];
List<String> get _months => [
  tr('janvier', 'January'),
  tr('février', 'February'),
  tr('mars', 'March'),
  tr('avril', 'April'),
  tr('mai', 'May'),
  tr('juin', 'June'), //
  tr('juillet', 'July'),
  tr('août', 'August'),
  tr('septembre', 'September'),
  tr('octobre', 'October'),
  tr('novembre', 'November'),
  tr('décembre', 'December'),
];
