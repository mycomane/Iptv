import '../lang.dart';

import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../sheet/title_sheet.dart';
import 'touch.dart';

/// Les images d'un titre, en grand : on glisse du doigt, ou gauche et droite.
class PicturesScreen extends StatefulWidget {
  const PicturesScreen({
    super.key,
    required this.pictures,
    required this.first,
  });

  final List<SheetImage> pictures;
  final int first;

  @override
  State<PicturesScreen> createState() => _PicturesScreenState();
}

class _PicturesScreenState extends State<PicturesScreen> {
  static const _duration = Duration(milliseconds: 250);
  late final _pages = PageController(initialPage: widget.first);

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  void _next() =>
      unawaited(_pages.nextPage(duration: _duration, curve: Curves.easeOut));

  void _previous() => unawaited(
    _pages.previousPage(duration: _duration, curve: Curves.easeOut),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.black,
    body: CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.arrowRight): _next,
        const SingleActivator(LogicalKeyboardKey.arrowLeft): _previous,
      },
      child: Focus(
        autofocus: true,
        child: Stack(
          children: [
            PageView.builder(
              controller: _pages,
              itemCount: widget.pictures.length,
              itemBuilder: (_, i) => Image.network(
                widget.pictures[i].url('w1280'),
                fit: BoxFit.contain,
                cacheWidth: 1280,
                errorBuilder: (_, _, _) => Center(
                  child: Text(
                    tr(
                      'Cette image ne se charge pas.',
                      'This picture won’t load.',
                    ),
                  ),
                ),
              ),
            ),
            const SafeArea(child: ScreenBack()),
          ],
        ),
      ),
    ),
  );
}
