import '../lang.dart';

import 'package:material_ui/material_ui.dart';

import '../xtream/models.dart';
import 'focus_tile.dart';
import 'panes.dart';

/// Ramène aux rangées du début, à droite des catégories.
class FeaturedTile extends StatelessWidget {
  const FeaturedTile({
    super.key,
    required this.focusNode,
    required this.selected,
    required this.onPressed,
  });

  final FocusNode focusNode;
  final bool selected;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => FocusTile(
    label: tr('En vedette', 'Featured'),
    leading: const Icon(Icons.star_outline),
    focusNode: focusNode,
    autofocus: true,
    selected: selected,
    onPressed: onPressed,
  );
}

/// Les catégories d'une section. Sur un téléphone, [featured] passe devant.
class CategoryList extends StatelessWidget {
  const CategoryList({
    super.key,
    required this.controller,
    required this.featured,
    required this.categories,
    required this.selected,
    required this.autofocus,
    required this.onPressed,
  });

  final KeptScroll controller;
  final Widget? featured;
  final List<LiveCategory> categories;
  final LiveCategory? selected;
  final bool autofocus;
  final void Function(LiveCategory category) onPressed;

  @override
  Widget build(BuildContext context) => CustomScrollView(
    controller: controller,
    slivers: [
      if (featured case final featured?) ...[
        SliverToBoxAdapter(child: featured),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 22, 24, 10),
            child: Text(
              tr('Catégories', 'Categories'),
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
      ],
      SliverList.builder(
        itemCount: categories.length,
        itemBuilder: (_, i) => FocusTile(
          label: categories[i].name,
          autofocus: autofocus && i == 0,
          selected: categories[i].id == selected?.id,
          onPressed: () => onPressed(categories[i]),
        ),
      ),
    ],
  );
}
