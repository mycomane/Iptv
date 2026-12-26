import 'package:material_ui/material_ui.dart';

import '../playback/journal.dart';
import '../version.dart';
import 'focus_tile.dart';

class JournalScreen extends StatelessWidget {
  const JournalScreen({super.key, required this.journal});

  final Journal journal;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Journal des gels · version $appVersion')),
    body: ListenableBuilder(
      listenable: journal,
      builder: (context, _) {
        final entries = journal.entries.reversed.toList();
        if (entries.isEmpty) {
          return const Center(child: Text('Rien à signaler.'));
        }
        return ListView.builder(
          itemCount: entries.length + 1,
          itemBuilder: (_, i) {
            if (i == 0) {
              return const Padding(
                padding: EdgeInsets.fromLTRB(28, 0, 28, 12),
                child: Text(
                  'Compare l’heure avec les coupures que montre l’appli de ton '
                  'fournisseur Internet.',
                ),
              );
            }
            final entry = entries[i - 1];
            return FocusTile(
              label: '${_time(entry.at)}   ${entry.channel}',
              subtitle: entry.message,
              subtitleLines: 3,
              autofocus: i == 1,
              onPressed: () {},
            );
          },
        );
      },
    ),
  );

  static String _time(DateTime at) {
    String two(int n) => '$n'.padLeft(2, '0');
    return '${two(at.day)}/${two(at.month)} '
        '${two(at.hour)}:${two(at.minute)}:${two(at.second)}';
  }
}
