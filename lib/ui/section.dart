import 'package:material_ui/material_ui.dart';

import '../vod/models.dart';

/// Les trois sections, chacune avec son pictogramme et une couleur du logo. La couleur dit où l'on
/// est dans l'appli; le blanc, lui, dit toujours où est la manette.
enum Section {
  live(Icons.live_tv, Color(0xFF46B8F0)),
  series(Icons.video_library, Color(0xFFB07CFF)),
  movies(Icons.movie, Color(0xFFFF8A6B));

  const Section(this.icon, this.color);

  factory Section.of(TitleKind kind) =>
      kind == TitleKind.series ? series : movies;

  final IconData icon;
  final Color color;
}

/// Donne la couleur de [section] à tout ce que contient [child].
class SectionTheme extends StatelessWidget {
  const SectionTheme(this.section, {super.key, required this.child});

  final Section section;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Theme(
      data: theme.copyWith(
        colorScheme: colors.copyWith(
          primary: section.color,
          onPrimary: colors.surface,
          primaryContainer: Color.lerp(colors.surface, section.color, 0.35),
          onPrimaryContainer: colors.onSurface,
          // Le fond des barres de progression.
          secondaryContainer: colors.surfaceContainerHighest,
        ),
      ),
      child: child,
    );
  }
}
