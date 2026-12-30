import '../lang.dart';

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

import '../cast/cast_control.dart';
import '../cast/cast_devices.dart';
import '../cast/cast_target.dart';
import 'film_screen.dart' show clock;
import 'player_button.dart';
import 'touch.dart';

/// Demande sur quelle télé envoyer l'image.
Future<CastTarget?> chooseTv(BuildContext context) async {
  final devices = CastDevices.instance;
  final looking = devices.look();
  final chosen = await showDialog<CastTarget>(
    context: context,
    builder: (_) => _TvList(looking: looking),
  );
  unawaited(devices.stopLooking());
  return chosen;
}

class _TvList extends StatefulWidget {
  const _TvList({required this.looking});

  /// Se termine quand on sait si une télé AirPlay est déjà choisie.
  final Future<void> looking;

  @override
  State<_TvList> createState() => _TvListState();
}

class _TvListState extends State<_TvList> {
  bool _ready = false;
  String? _before;

  @override
  void initState() {
    super.initState();
    final devices = CastDevices.instance..addListener(_onChange);
    unawaited(
      widget.looking.whenComplete(() {
        _before = devices.airPlay;
        _ready = true;
      }),
    );
  }

  @override
  void dispose() {
    CastDevices.instance.removeListener(_onChange);
    super.dispose();
  }

  /// La télé vient d'être choisie dans la liste d'Apple : on commence. Sinon
  /// elle ne reçoit que le son, avec une note de musique.
  void _onChange() {
    final devices = CastDevices.instance;
    if (!_ready || devices.airPlay == _before) return;
    _before = devices.airPlay;
    if (_before == null || !mounted) return;
    if (ModalRoute.of(context)?.isCurrent ?? false) {
      Navigator.of(context).pop(devices.airPlayTarget());
    }
  }

  @override
  Widget build(BuildContext context) {
    final devices = CastDevices.instance;
    void choose(CastTarget target) => Navigator.of(context).pop(target);
    return ListenableBuilder(
      listenable: devices,
      builder: (context, _) => AlertDialog(
        title: Text(tr('Envoyer à la télé', 'Send to TV')),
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
                  ListTile(
                    leading: SizedBox.square(
                      dimension: 24,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                    title: Text(
                      tr('Recherche de Chromecast…', 'Looking for Chromecast…'),
                    ),
                    subtitle: Text(
                      tr(
                        'La télé doit être allumée, sur le même Wi-Fi.',
                        'The TV must be on, on the same Wi-Fi.',
                      ),
                    ),
                  ),
                ListTile(
                  onTap: () => unawaited(devices.pickAirPlay()),
                  title: Text(
                    tr('Choisir une télé AirPlay', 'Choose an AirPlay TV'),
                  ),
                  subtitle: Text(
                    tr(
                      'L’envoi commence dès que tu l’as choisie.',
                      'It starts as soon as you choose it.',
                    ),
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
            child: Text(tr('Annuler', 'Cancel')),
          ),
        ],
      ),
    );
  }
}

/// Remplace l'image pendant qu'elle est sur la télé.
class CastView extends StatelessWidget {
  const CastView({
    super.key,
    required this.caster,
    required this.title,
    this.onNext,
  });

  final CastControl caster;
  final String title;

  /// Épisode suivant.
  final VoidCallback? onNext;

  @override
  Widget build(BuildContext context) {
    final texts = Theme.of(context).textTheme;
    final ready =
        caster.state == CastState.playing || caster.state == CastState.paused;
    final film = caster.error == null && caster.duration > Duration.zero;
    void skip(int seconds) =>
        caster.seekTo(caster.position + Duration(seconds: seconds));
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
                    if (caster.diagnosis case final text when text != '')
                      Text(
                        text,
                        textAlign: TextAlign.center,
                        style: texts.bodySmall,
                      ),
                    if (film) _SeekBar(caster: caster),
                    if (caster.error == null)
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        spacing: 16,
                        children: [
                          if (film)
                            PlayerButton(
                              icon: Icons.replay_10,
                              label: tr('Reculer', 'Back'),
                              named: false,
                              onPressed: () => skip(-10),
                            ),
                          PlayerButton(
                            icon: caster.state == CastState.paused
                                ? Icons.play_arrow
                                : Icons.pause,
                            label: caster.state == CastState.paused
                                ? tr('Reprendre', 'Resume')
                                : 'Pause',
                            main: true,
                            named: false,
                            onPressed: ready ? caster.togglePause : () {},
                          ),
                          if (film)
                            PlayerButton(
                              icon: Icons.forward_30,
                              label: tr('Avancer', 'Forward'),
                              named: false,
                              onPressed: () => skip(30),
                            ),
                          if (onNext case final next?)
                            PlayerButton(
                              icon: Icons.skip_next,
                              label: tr('Épisode suivant', 'Next episode'),
                              named: false,
                              onPressed: next,
                            ),
                        ],
                      ),
                    FilledButton.tonal(
                      onPressed: () => unawaited(caster.stop()),
                      child: Text(tr('Revenir sur l’iPhone', 'Back to iPhone')),
                    ),
                    if (caster.error == null)
                      Text(
                        tr(
                          'Tu peux changer d’appli ou verrouiller l’iPhone. Reste '
                              'sur cet écran de Trivue : le quitter arrête la télé.',
                          'You can switch apps or lock the iPhone. Stay on this Trivue screen: leaving it stops the TV.',
                        ),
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

/// Où en est le film sur la télé.
class _SeekBar extends StatefulWidget {
  const _SeekBar({required this.caster});

  final CastControl caster;

  @override
  State<_SeekBar> createState() => _SeekBarState();
}

class _SeekBarState extends State<_SeekBar> {
  /// Sous le doigt : la télé ne saute qu'une fois le doigt levé.
  double? _held;

  @override
  Widget build(BuildContext context) {
    final duration = widget.caster.duration;
    final at =
        _held ??
        (widget.caster.position.inMilliseconds / duration.inMilliseconds).clamp(
          0.0,
          1.0,
        );
    return Row(
      spacing: 12,
      children: [
        Text(clock(duration * at)),
        Expanded(
          child: Slider(
            value: at,
            onChanged: (v) => setState(() => _held = v),
            onChangeEnd: (v) {
              widget.caster.seekTo(duration * v);
              setState(() => _held = null);
            },
          ),
        ),
        Text(clock(duration)),
      ],
    );
  }
}
