import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

import '../cast/cast_devices.dart';
import '../cast/cast_target.dart';
import '../cast/caster.dart';
import 'player_button.dart';
import 'touch.dart';

/// Demande sur quelle télé envoyer l'image.
Future<CastTarget?> chooseTv(BuildContext context) async {
  final devices = CastDevices.instance;
  unawaited(devices.look());
  final chosen = await showDialog<CastTarget>(
    context: context,
    builder: (_) => const _TvList(),
  );
  unawaited(devices.stopLooking());
  return chosen;
}

class _TvList extends StatelessWidget {
  const _TvList();

  @override
  Widget build(BuildContext context) {
    final devices = CastDevices.instance;
    void choose(CastTarget target) => Navigator.of(context).pop(target);
    return ListenableBuilder(
      listenable: devices,
      builder: (context, _) => AlertDialog(
        title: const Text('Envoyer à la télé'),
        contentPadding: const EdgeInsets.fromLTRB(8, 12, 8, 8),
        content: SizedBox(
          width: 360,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final tv in devices.chromecasts)
                  ListTile(
                    leading: const Icon(Icons.cast),
                    title: Text(tv.name),
                    subtitle: const Text('Chromecast'),
                    onTap: () => choose(devices.chromecast(tv)),
                  ),
                if (devices.airPlay case final name?)
                  ListTile(
                    leading: const Icon(Icons.airplay),
                    title: Text(name),
                    subtitle: const Text('AirPlay'),
                    onTap: () => choose(devices.airPlayTarget()),
                  ),
                if (devices.chromecasts.isEmpty)
                  const ListTile(
                    leading: SizedBox.square(
                      dimension: 24,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                    title: Text('Recherche de Chromecast…'),
                    subtitle: Text(
                      'La télé doit être allumée, sur le même Wi-Fi.',
                    ),
                  ),
                ListTile(
                  title: const Text('Choisir une télé AirPlay'),
                  subtitle: const Text(
                    'Touche le symbole, puis choisis-la ci-dessus.',
                  ),
                  leading: SizedBox.square(
                    dimension: 40,
                    child: defaultTargetPlatform == TargetPlatform.iOS
                        ? UiKitView(
                            viewType: 'trivue/airplay-button',
                            gestureRecognizers: {
                              Factory<OneSequenceGestureRecognizer>(
                                EagerGestureRecognizer.new,
                              ),
                            },
                          )
                        : null,
                  ),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Annuler'),
          ),
        ],
      ),
    );
  }
}

/// Remplace l'image pendant qu'elle est sur la télé.
class CastView extends StatelessWidget {
  const CastView({super.key, required this.caster, required this.title});

  final Caster caster;
  final String title;

  @override
  Widget build(BuildContext context) {
    final texts = Theme.of(context).textTheme;
    final ready =
        caster.state == CastState.playing || caster.state == CastState.paused;
    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Stack(
          children: [
            const Align(alignment: Alignment.topLeft, child: ScreenBack()),
            Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 32),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  spacing: 16,
                  children: [
                    if (caster.error == null && !ready)
                      const CircularProgressIndicator()
                    else
                      Icon(
                        caster.error == null
                            ? Icons.cast_connected
                            : Icons.error_outline,
                        size: 56,
                      ),
                    Text(
                      title,
                      style: texts.titleLarge,
                      textAlign: TextAlign.center,
                    ),
                    Text(caster.message, textAlign: TextAlign.center),
                    if (caster.error == null)
                      PlayerButton(
                        icon: caster.state == CastState.paused
                            ? Icons.play_arrow
                            : Icons.pause,
                        label: caster.state == CastState.paused
                            ? 'Reprendre'
                            : 'Pause',
                        main: true,
                        named: false,
                        onPressed: ready ? caster.togglePause : () {},
                      ),
                    FilledButton.tonal(
                      onPressed: () => unawaited(caster.stop()),
                      child: const Text('Revenir sur l’iPhone'),
                    ),
                    if (caster.error == null)
                      Text(
                        'Tu peux changer d’appli ou verrouiller l’iPhone. Reste '
                        'sur cet écran de Trivue : le quitter arrête la télé.',
                        textAlign: TextAlign.center,
                        style: texts.bodySmall,
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
