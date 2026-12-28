import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

bool _androidTouch = false;

/// Tout se fait au doigt : iPhone, téléphone et tablette. Faux sur la télé.
bool get touchOnly =>
    defaultTargetPlatform == TargetPlatform.iOS || _androidTouch;

@visibleForTesting
set androidTouch(bool touch) => _androidTouch = touch;

/// À appeler avant le premier écran. La même appli Android sert la télé et le
/// téléphone.
Future<void> findTouch() async {
  if (defaultTargetPlatform != TargetPlatform.android) return;
  try {
    _androidTouch =
        await const MethodChannel('iptv/device').invokeMethod<bool>('touch') ??
        false;
  } on Exception {
    // Dans le doute, la manette : au doigt, elle marche aussi.
  }
}

/// Sens permis sur un téléphone.
enum ScreenTurn {
  /// Les menus.
  upright([DeviceOrientation.portraitUp]),

  /// L'image couchée, même si la rotation est verrouillée.
  wide([DeviceOrientation.landscapeLeft, DeviceOrientation.landscapeRight]),

  /// L'image suit le téléphone.
  free([
    DeviceOrientation.portraitUp,
    DeviceOrientation.landscapeLeft,
    DeviceOrientation.landscapeRight,
  ]);

  const ScreenTurn(this.allowed);

  final List<DeviceOrientation> allowed;
}

void turnScreen(ScreenTurn turn) {
  if (!touchOnly) return;
  // Une tablette se tient dans tous les sens, même dans les menus.
  final view = WidgetsBinding.instance.platformDispatcher.implicitView;
  final tablet =
      view != null &&
      (view.physicalSize / view.devicePixelRatio).shortestSide >= 600;
  unawaited(
    SystemChrome.setPreferredOrientations(
      tablet && turn == ScreenTurn.upright
          ? DeviceOrientation.values
          : turn.allowed,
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
