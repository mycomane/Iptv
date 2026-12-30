import '../lang.dart';

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../cast/cast_devices.dart';
import '../cast/caster.dart';
import '../catalog/catalog.dart';
import '../catalog/channel_name.dart';
import '../catalog/channel_versions.dart';
import '../favorites/favorites.dart';
import '../playback/device_memory.dart';
import '../playback/floating_window.dart';
import '../playback/journal.dart';
import '../playback/live_player.dart';
import '../playback/playback_session.dart';
import '../playback/reserve_policy.dart';
import '../xtream/client.dart';
import '../xtream/models.dart';
import 'cast_ui.dart';
import 'focus_tile.dart';
import 'player_frame.dart';

class PlayerScreen extends StatefulWidget {
  const PlayerScreen({
    super.key,
    required this.channel,
    required this.client,
    required this.catalog,
    required this.favorites,
  });

  final LiveChannel channel;
  final XtreamClient client;
  final Catalog catalog;
  final Favorites favorites;

  @override
  State<PlayerScreen> createState() => _PlayerScreenState();
}

class _PlayerScreenState extends State<PlayerScreen>
    with WidgetsBindingObserver {
  static const _noticeDuration = Duration(seconds: 5);

  late final _player = LivePlayer(
    source: widget.client.liveStreamUri(widget.channel),
    output: defaultTargetPlatform == TargetPlatform.android
        ? VideoOutput.direct
        : VideoOutput.standard,
    onEvent: _log,
  );

  late final _floating = FloatingWindow(
    live: true,
    onPlaying: (playing) {
      if (playing == _player.paused) _player.togglePause();
    },
    onSkip: (_) {},
    onClosed: _player.close,
    onRedrawn: _player.redrawn,
  );

  late final _caster = Caster.onDevice(
    onEvent: (message) =>
        Journal.instance.add(_versions[_player.current].name, message),
  );
  bool _casting = false;

  /// Mêmes positions que dans [_player].
  late List<LiveChannel> _versions = [widget.channel];
  int _switches = 0;
  int _shown = 0;
  String? _notice;
  Timer? _noticeTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _player.addListener(_onPlayer);
    _floating.addListener(_onPlayer);
    _caster.addListener(_onCast);
    unawaited(_open());
    unawaited(_findVersions());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _noticeTimer?.cancel();
    _caster.dispose();
    _floating.dispose();
    _player.dispose();
    super.dispose();
  }

  Future<void> _onBackground() async {
    // La télé continue; c'est l'iPhone qui lui sert la vidéo.
    if (_casting || await _floating.holds() || !mounted) return;
    // Revenu entre-temps ?
    final state = WidgetsBinding.instance.lifecycleState;
    if (state != AppLifecycleState.resumed) _player.close();
  }

  /// Dans la petite fenêtre d'Android, l'appli est visible sans être active.
  bool _visible(AppLifecycleState state) =>
      state == AppLifecycleState.resumed ||
      state == AppLifecycleState.inactive && _floating.shrunk;

  /// En arrière-plan, on libère la connexion : l'abonnement n'en permet
  /// souvent qu'une, et un autre appareil peut en avoir besoin. Sauf si l'image
  /// continue dans la petite fenêtre.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) unawaited(_onBackground());
    if (_visible(state) && _player.session == null && !_casting) {
      unawaited(_open());
    }
  }

  Future<void> _sendToTv() async {
    final target = await chooseTv(context);
    if (target == null || !mounted) return;
    _caster.format = _player.session?.stats.format ?? '';
    setState(() => _casting = true);
    _player.close();
    await _floating.suspend();
    final from = _player.current;
    await _caster.start(target, [
      for (final (i, v) in _versions.indexed.skip(from))
        (uri: widget.client.liveStreamUri(v), label: _quality(i)),
    ], _versions[from].name);
  }

  /// La télé s'arrête : l'image revient ici.
  void _onCast() {
    if (!mounted) return;
    setState(() {});
    if (!_casting || _caster.active) return;
    _casting = false;
    unawaited(_floating.resume());
    final state = WidgetsBinding.instance.lifecycleState;
    if (state == null || state == AppLifecycleState.resumed) unawaited(_open());
  }

  Future<void> _open() async {
    final maxBytes = ReservePolicy.maxBytes(await availableMemory());
    if (mounted) await _player.open(maxBytes);
  }

  Future<void> _findVersions() async {
    final versions = await channelVersions(widget.catalog, widget.channel);
    if (!mounted) return;
    _versions = versions;
    _player.setVersions([
      for (final v in versions) widget.client.liveStreamUri(v),
    ], versions.indexOf(widget.channel));
    _shown = _player.current;
  }

  void _log(String message) =>
      Journal.instance.add(_versions[_player.current].name, message);

  /// Annonce une bascule automatique, quelques secondes.
  void _onPlayer() {
    if (!mounted) return;
    setState(() {});
    _floating.update(
      // Flux fermé : le son est rendu aux autres applis.
      paused: _player.paused || _player.session == null,
    );
    if (_player.switches != _switches) {
      _switches = _player.switches;
      final quality = _quality(_player.current);
      _noticeTimer?.cancel();
      _noticeTimer = Timer(
        _noticeDuration,
        () => setState(() => _notice = null),
      );
      _notice = _player.current > _shown
          ? tr(
              'Connexion faible : passage en $quality',
              'Weak connection: switching to $quality',
            )
          : tr(
              'Connexion rétablie : retour en $quality',
              'Connection restored: back to $quality',
            );
      _log(_notice!);
    }
    _shown = _player.current;
  }

  String _quality(int index) =>
      ChannelName.parse(_versions[index].name).qualityLabel;

  Future<void> _chooseQuality() async {
    final chosen = await showDialog<(int, bool)>(
      context: context,
      builder: (context) {
        Widget option(String label, int index, {required bool automatic}) {
          final selected =
              _player.automatic == automatic &&
              (automatic || _player.current == index);
          return FocusTile(
            label: label,
            selected: selected,
            autofocus: selected,
            onPressed: () => Navigator.of(context).pop((index, automatic)),
          );
        }

        return SimpleDialog(
          title: Text(tr('Qualité', 'Quality')),
          children: [
            option(
              tr(
                'Auto : baisse si la connexion faiblit',
                'Auto: lowers if the connection weakens',
              ),
              0,
              automatic: true,
            ),
            for (final (i, _) in _versions.indexed)
              option(
                tr('Toujours ${_quality(i)}', 'Always ${_quality(i)}'),
                i,
                automatic: false,
              ),
          ],
        );
      },
    );
    if (chosen case (final index, final automatic) when mounted) {
      _player.choose(index, automatic: automatic);
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.favorites,
    builder: (context, _) => _casting
        ? CastView(caster: _caster, title: _versions[_player.current].name)
        : PlayerFrame(
            session: _player.session,
            subject: tr('La chaîne', 'The channel'),
            failed: _player.failed,
            paused: _player.paused,
            onTogglePause: _player.togglePause,
            notice: _notice,
            output: _player.output,
            onToggleOutput: _player.toggleOutput,
            floating: _floating,
            counters: {
              tr('Gels', 'Freezes'): '${_player.freezes}',
              tr('Bascules', 'Switches'): '${_player.switches}',
            },
            actions: [
              (
                icon: widget.favorites.contains(widget.channel)
                    ? Icons.check
                    : Icons.add,
                label: widget.favorites.contains(widget.channel)
                    ? tr('Retirer de Ma liste', 'Remove from My List')
                    : tr('Ajouter à Ma liste', 'Add to My List'),
                onPressed: () =>
                    unawaited(widget.favorites.toggle(widget.channel)),
              ),
              if (_versions.length > 1)
                (
                  icon: Icons.high_quality_outlined,
                  label: _player.automatic
                      ? tr(
                          'Qualité : Auto (${_quality(_player.current)})',
                          'Quality: Auto (${_quality(_player.current)})',
                        )
                      : tr(
                          'Qualité : ${_quality(_player.current)}',
                          'Quality: ${_quality(_player.current)}',
                        ),
                  onPressed: () => unawaited(_chooseQuality()),
                ),
              if (CastDevices.supported)
                (
                  icon: Icons.cast,
                  label: tr('Envoyer à la télé', 'Send to TV'),
                  onPressed: () => unawaited(_sendToTv()),
                ),
            ],
            info: (session) => Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 12,
              children: [
                Text(
                  _versions[_player.current].name,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                Row(
                  spacing: 12,
                  children: [
                    SizedBox(
                      width: 160,
                      child: LinearProgressIndicator(
                        value: (session.stats.reserve / session.policy.target)
                            .clamp(0, 1),
                      ),
                    ),
                    Text(
                      tr(
                        'Réserve ${session.stats.reserve.round()} s',
                        'Buffer ${session.stats.reserve.round()} s',
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
  );
}
