import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../ui/touch.dart';

/// L'image dans l'image : la vidéo flotte par-dessus les autres applis. L'iPhone
/// montre la vidéo à part; Android rapetisse toute l'appli. Rien sur la télé.
class FloatingWindow extends ChangeNotifier {
  FloatingWindow({
    required this.live,
    required this.onPlaying,
    required this.onSkip,
    required this.onClosed,
    this.onRedrawn,
  }) {
    if (!touchOnly) return;
    _current = this;
    _channel.setMethodCallHandler((call) async => _current?._onCall(call));
    _enable();
  }

  static const _channel = MethodChannel('trivue/pip');
  static FloatingWindow? _current;

  final bool live;

  /// Lecture ou pause demandée depuis la petite fenêtre.
  final void Function(bool playing) onPlaying;
  final void Function(Duration step) onSkip;

  /// Fermée pendant qu'on est dans une autre appli.
  final VoidCallback onClosed;

  /// mpv a changé sa façon de dessiner, à cette position en secondes.
  final void Function(double position)? onRedrawn;

  bool available = false;
  bool open = false;
  String _size = '';

  static bool get _shrinks => defaultTargetPlatform == TargetPlatform.android;

  /// L'appli entière est dans la petite fenêtre : ne montrer que l'image.
  bool get shrunk => open && _shrinks;

  Future<T?> _call<T>(String method, [Object? arguments]) async {
    if (!identical(_current, this)) return null;
    try {
      return await _channel.invokeMethod<T>(method, arguments);
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  Future<void> _enable() async {
    _size = '';
    available = await _call<bool>('enable', {'live': live}) ?? false;
    if (identical(_current, this)) notifyListeners();
  }

  Future<void> _onCall(MethodCall call) async {
    switch ((call.method, call.arguments)) {
      case ('open', _):
        open = true;
        notifyListeners();
      case ('closed', final bool elsewhere):
        open = false;
        notifyListeners();
        if (elsewhere) onClosed();
      case ('redrawn', final double position):
        onRedrawn?.call(position);
      case ('playing', final bool playing):
        onPlaying(playing);
      case ('skip', final double seconds):
        onSkip(Duration(milliseconds: (seconds * 1000).round()));
    }
  }

  /// Pendant que l'image est sur une télé, il n'y a rien à faire flotter.
  Future<void> suspend() async {
    await _call<void>('disable');
    available = false;
  }

  Future<void> resume() => _enable();

  Future<void> start() => _call<bool>('start');

  /// À demander quand l'appli passe en arrière-plan : la petite fenêtre a-t-elle
  /// pris le relais ? iOS peut mettre un instant à l'ouvrir.
  Future<bool> holds() async {
    // Android ne met pas en arrière-plan une appli dans la petite fenêtre : elle
    // vient d'être fermée, ou l'écran est verrouillé.
    if (!available || _shrinks) return false;
    for (var i = 0; i < 6; i++) {
      if (await _call<bool>('holds') ?? false) return true;
      await Future<void>.delayed(const Duration(milliseconds: 200));
    }
    return false;
  }

  /// Ce que la petite fenêtre montre : lecture ou pause, et l'avancement.
  void update({
    required bool paused,
    Duration position = Duration.zero,
    Duration duration = Duration.zero,
  }) {
    if (!available) return;
    _call<void>('update', {
      'paused': paused,
      'position': position.inMilliseconds / 1000,
      'duration': duration.inMilliseconds / 1000,
    });
  }

  /// Forme de la petite fenêtre, « 1280 × 720 ». L'iPhone la connaît déjà.
  void shape(String size) {
    if (!available || !_shrinks || size == _size) return;
    final sides = [for (final s in size.split(' × ')) ?int.tryParse(s)];
    if (sides.length != 2) return;
    _size = size;
    _call<void>('shape', {'width': sides.first, 'height': sides.last});
  }

  @override
  void dispose() {
    if (identical(_current, this)) {
      _call<void>('disable');
      _current = null;
    }
    super.dispose();
  }
}
