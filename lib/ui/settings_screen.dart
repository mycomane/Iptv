import '../lang.dart';

import 'package:material_ui/material_ui.dart';

import '../version.dart';
import 'focus_tile.dart';
import 'touch.dart';

typedef SettingsItem = ({
  IconData icon,
  String label,

  /// À quoi ça sert, en une phrase.
  String description,
  VoidCallback onPressed,
});

/// Tout ce qui ne sert pas à choisir quoi regarder.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key, required this.items});

  final List<SettingsItem> items;

  @override
  Widget build(BuildContext context) {
    final texts = Theme.of(context).textTheme;
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 16, 24, 12),
                  child: Row(
                    children: [
                      const ScreenBack(),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          tr('Paramètres', 'Settings'),
                          style: texts.headlineMedium,
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: ListView(
                    padding: EdgeInsets.only(
                      bottom: 16 + MediaQuery.paddingOf(context).bottom,
                    ),
                    children: [
                      for (final (i, item) in items.indexed)
                        FocusTile(
                          label: item.label,
                          subtitle: item.description,
                          subtitleLines: 3,
                          leading: Icon(item.icon),
                          trailing: const Icon(Icons.chevron_right),
                          autofocus: i == 0,
                          onPressed: item.onPressed,
                        ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(28, 16, 28, 0),
                        child: Text(
                          'Trivue · version $appVersion',
                          style: texts.bodySmall,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
