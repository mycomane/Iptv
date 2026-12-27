import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// Appareil sans manette ni bouton « Retour » : l'iPhone.
bool get touchOnly => defaultTargetPlatform == TargetPlatform.iOS;

/// Sur l'iPhone, les menus restent debout et l'image se couche.
void turnScreen({required bool landscape}) {
  if (!touchOnly) return;
  unawaited(
    SystemChrome.setPreferredOrientations(
      landscape
          ? const [
              DeviceOrientation.landscapeLeft,
              DeviceOrientation.landscapeRight,
            ]
          : const [DeviceOrientation.portraitUp],
    ),
  );
}

extension Highlighted on Set<WidgetState> {
  /// L'élément où se trouve la manette. Au doigt, il n'y a rien à montrer.
  bool get highlighted => contains(WidgetState.focused) && !touchOnly;
}

/// Flèche pour quitter l'écran; rien sur la télé, qui a son bouton « Retour ».
class ScreenBack extends StatelessWidget {
  const ScreenBack({super.key});

  @override
  Widget build(BuildContext context) => touchOnly
      ? BackButton(onPressed: () => Navigator.of(context).pop())
      : const SizedBox.shrink();
}
