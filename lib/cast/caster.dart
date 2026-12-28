import '../lang.dart';

import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';

import '../playback/live_relay.dart';
import '../playback/relay.dart';
import 'cast_devices.dart';
import 'cast_server.dart';
import 'cast_target.dart';
import 'ts_segmenter.dart';

/// Une version de la chaîne. L'adresse contient les identifiants : ne jamais
/// l'afficher ni l'envoyer à la télé.
typedef CastSource = ({Uri uri, String label});

/// Envoie une chaîne à une télé : reçoit le flux, le découpe et le sert.
class Caster extends ChangeNotifier {
  Caster({this.host = _wifiAddress, this.awake});

  /// Adresse de l'appareil vue par la télé.
  final Future<String?> Function() host;
  final Future<void> Function(bool on)? awake;

  /// Le temps que le fournisseur constate la fermeture de l'ancienne connexion.
  static const _releaseDelay = Duration(milliseconds: 700);
  static const _patience = Duration(seconds: 45);

  CastTarget? target;
  CastState state = CastState.waiting;

  /// Pourquoi ça n'a pas marché.
  String? error;

  /// Version envoyée.
  String? label;
  RelayStatus? _relayStatus;
  LiveRelay? _relay;
  CastServer? _server;
  int _run = 0;

  bool get active => target != null;

  String get message {
    final name = target?.name ?? tr('la télé', 'the TV');
    if (error case final error?) return error;
    return switch (state) {
      CastState.playing => tr('Sur $name', 'On $name'),
      CastState.paused => tr('En pause sur $name', 'Paused on $name'),
      _ when _relayStatus == RelayStatus.refused => tr(
        'Le fournisseur refuse la connexion. Nouvel essai…',
        'Your provider refused the connection. Trying again…',
      ),
      _ when _relayStatus == RelayStatus.interrupted => tr(
        'Connexion coupée. Nouvel essai…',
        'Connection lost. Trying again…',
      ),
      _ => tr(
        'Préparation de l’image pour $name…',
        'Preparing the picture for $name…',
      ),
    };
  }

  /// [sources] va de la version voulue à la plus légère. Fermer le lecteur
  /// avant : l'abonnement n'a souvent qu'une connexion.
  Future<void> start(
    CastTarget target,
    List<CastSource> sources,
    String title,
  ) async {
    await _close();
    final run = ++_run;
    bool active() => run == _run;
    this.target = target;
    state = CastState.waiting;
    error = _relayStatus = null;
    notifyListeners();
    await awake?.call(true);
    final address = await host();
    if (!active()) return;
    if (address == null) {
      return _fail(
        tr(
          'Connecte l’iPhone au même Wi-Fi que la télé.',
          'Connect the iPhone to the same Wi-Fi as the TV.',
        ),
      );
    }
    for (final source in sources) {
      await Future<void>.delayed(_releaseDelay);
      if (!active()) return;
      label = source.label;
      final relay = await LiveRelay.start(
        source.uri,
        onStatus: (status, _) {
          if (!active()) return;
          // Un nouvel essai n'efface pas la cause affichée.
          if (status == RelayStatus.connecting) return;
          _relayStatus = status;
          notifyListeners();
        },
      );
      if (!active()) return relay.close();
      _relay = relay;
      final server = await CastServer.start(relay.uri, address);
      if (!active()) return server.close();
      _server = server;
      final TsVideo video;
      try {
        video = await server.ready.timeout(_patience);
      } on TimeoutException {
        if (active()) {
          _fail(
            tr(
              'La chaîne ne répond pas. Réessaie dans un moment.',
              'The channel isn’t responding. Try again in a moment.',
            ),
          );
        }
        return;
      }
      if (!active()) return;
      if (video != TsVideo.h264) {
        await _release();
        continue;
      }
      target.onState = (state) {
        if (!active()) return;
        if (state == CastState.failed) {
          return _fail(
            tr(
              '${target.name} n’a pas pu lire cette chaîne.',
              '${target.name} couldn’t play this channel.',
            ),
          );
        }
        this.state = state;
        if (state == CastState.ended) {
          unawaited(stop());
        } else {
          notifyListeners();
        }
      };
      return target.load(server.uri, title);
    }
    if (active()) {
      _fail(
        tr(
          'Cette chaîne est dans un format que la télé ne lit pas (HEVC).',
          'This channel uses a format the TV can’t play (HEVC).',
        ),
      );
    }
  }

  void togglePause() {
    if (state == CastState.paused) {
      target?.play();
    } else {
      target?.pause();
    }
  }

  void _fail(String message) {
    error = message;
    unawaited(target?.stop());
    unawaited(_release());
    notifyListeners();
  }

  Future<void> stop() async {
    _run++;
    await _close();
    notifyListeners();
  }

  Future<void> _close() async {
    final old = target;
    target = null;
    if (old == null) return;
    old.onState = null;
    await old.stop();
    await _release();
    await awake?.call(false);
  }

  Future<void> _release() async {
    final (server, relay) = (_server, _relay);
    _server = null;
    _relay = null;
    await server?.close();
    await relay?.close();
  }

  static Future<String?> _wifiAddress() async {
    final all = await NetworkInterface.list(type: InternetAddressType.IPv4);
    // `en0` est le Wi-Fi de l'iPhone.
    final wifi = all.where((i) => i.name == 'en0').firstOrNull;
    return wifi?.addresses.firstOrNull?.address;
  }

  @override
  void notifyListeners() {
    if (!_disposed) super.notifyListeners();
  }

  bool _disposed = false;

  @override
  void dispose() {
    _run++;
    unawaited(_close());
    _disposed = true;
    super.dispose();
  }

  static Caster onDevice() =>
      Caster(awake: (on) => CastDevices.instance.stayAwake(on));
}
