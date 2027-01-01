import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'cast_target.dart';
import 'google_cast.dart';
import 'sound_mixer.dart';

typedef Chromecast = ({String name, String host, int port, String model});

/// Les télés autour de l'iPhone. La partie iOS est dans Casting.swift.
class CastDevices extends ChangeNotifier {
  CastDevices._() {
    if (supported) _channel.setMethodCallHandler(_onCall);
  }

  static final instance = CastDevices._();
  static const _channel = MethodChannel('trivue/cast');

  static bool get supported => defaultTargetPlatform == TargetPlatform.iOS;

  final _chromecasts = <String, Chromecast>{};

  /// Télé AirPlay choisie dans la liste d'Apple.
  String? airPlay;
  _AirPlay? _playing;

  List<Chromecast> get chromecasts =>
      _chromecasts.values.toList()..sort((a, b) => a.name.compareTo(b.name));

  Future<void> look() async {
    _chromecasts.clear();
    airPlay = await _call<String>('route');
    notifyListeners();
    await _call<void>('browse', true);
  }

  /// Ouvre la liste des télés d'Apple.
  Future<void> pickAirPlay() => _call<void>('pick');

  Future<void> stopLooking() => _call<void>('browse', false);

  /// Garde l'appli éveillée en arrière-plan : c'est elle qui sert la vidéo.
  Future<void> stayAwake(bool on) => _call<void>('awake', on);

  CastTarget chromecast(Chromecast tv) =>
      GoogleCast(tv.host, port: tv.port, name: tv.name, model: tv.model);

  CastTarget airPlayTarget() => _playing = _AirPlay(name: airPlay ?? 'AirPlay');

  static Future<T?> _call<T>(String method, [Object? arguments]) async {
    if (!supported) return null;
    try {
      return await _channel.invokeMethod<T>(method, arguments);
    } on MissingPluginException {
      return null;
    }
  }

  Future<void> _onCall(MethodCall call) async {
    switch ((call.method, call.arguments)) {
      case ('found', final Map<Object?, Object?> tv):
        _chromecasts[tv['id']! as String] = (
          name: tv['name']! as String,
          host: tv['host']! as String,
          port: tv['port']! as int,
          model: tv['model'] as String? ?? '',
        );
        notifyListeners();
      case ('lost', final String id):
        _chromecasts.remove(id);
        notifyListeners();
      case ('route', final String? name):
        if (name == airPlay) return;
        airPlay = name;
        notifyListeners();
      case ('time', [final double at, final double length]):
        _playing
          ?.._time = at
          ..length = length;
      case ('state', final String state):
        _playing?.tell(CastState.values.byName(state));
    }
  }
}

/// Le lecteur d'Apple, qui passe lui-même la vidéo à la télé.
class _AirPlay extends CastTarget {
  _AirPlay({required super.name});

  @override
  bool get showsMusic => true;

  @override
  Future<void> load(Uri uri, String title, {double? from}) {
    _time = from ?? 0;
    length = 0;
    return CastDevices._call<void>('load', {'url': '$uri', 'from': from});
  }

  double _time = 0;

  @override
  double length = 0;

  @override
  double get position => _time;

  @override
  void seek(double seconds) {
    _time = seconds;
    CastDevices._call<void>('seek', seconds);
  }

  @override
  void play() => CastDevices._call<void>('play');

  @override
  void pause() => CastDevices._call<void>('pause');

  @override
  Future<void> stop() {
    onState = null;
    return CastDevices._call<void>('stop');
  }
}

/// La conversion du son, faite par iOS.
class AppleMixer implements SoundMixer {
  const AppleMixer();

  @override
  Future<bool> open(SoundKind sound) async =>
      await CastDevices._call<bool>('mix-open', {
        'kind': sound.kind,
        'setup': sound.setup,
        'rate': sound.rate,
        'channels': sound.channels,
        'frames': sound.frames,
      }) ??
      false;

  @override
  Future<List<Uint8List>?> mix(List<Uint8List> sounds) async =>
      (await CastDevices._call<List<Object?>>(
        'mix',
        sounds,
      ))?.cast<Uint8List>();
}
