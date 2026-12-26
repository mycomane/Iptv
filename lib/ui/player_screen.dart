import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:media_kit_video/media_kit_video.dart';

import '../catalog/catalog.dart';
import '../catalog/channel_name.dart';
import '../catalog/channel_versions.dart';
import '../favorites/favorites.dart';
import '../playback/device_memory.dart';
import '../playback/journal.dart';
import '../playback/live_player.dart';
import '../playback/live_relay.dart';
import '../playback/live_session.dart';
import '../playback/reserve_policy.dart';
import '../xtream/client.dart';
import '../xtream/models.dart';
import 'focus_tile.dart';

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
  static const _bannerDuration = Duration(seconds: 5);

  final _screenFocus = FocusNode(debugLabel: 'lecteur');
  final _pauseFocus = FocusNode(debugLabel: 'pause');

  late final _player = LivePlayer(
    source: widget.client.liveStreamUri(widget.channel),
    output: defaultTargetPlatform == TargetPlatform.android
        ? VideoOutput.direct
        : VideoOutput.standard,
    onEvent: _log,
  );

  /// Mêmes positions que dans [_player].
  late List<LiveChannel> _versions = [widget.channel];
  int _switches = 0;
  int _shown = 0;
  String? _notice;
  Timer? _noticeTimer;
  bool _banner = false;
  bool _details = false;
  Timer? _hideTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersive));
    _player.addListener(_onPlayer);
    unawaited(_open());
    unawaited(_findVersions());
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _showBanner();
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _hideTimer?.cancel();
    _noticeTimer?.cancel();
    _player.dispose();
    _pauseFocus.dispose();
    _screenFocus.dispose();
    unawaited(SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge));
    super.dispose();
  }

  /// En arrière-plan, on libère la connexion : l'abonnement n'en permet
  /// souvent qu'une, et un autre appareil peut en avoir besoin.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) _player.close();
    if (state == AppLifecycleState.resumed && _player.session == null) {
      unawaited(_open());
    }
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
    if (_player.switches != _switches) {
      _switches = _player.switches;
      final quality = _quality(_player.current);
      _noticeTimer?.cancel();
      _noticeTimer = Timer(
        _bannerDuration,
        () => setState(() => _notice = null),
      );
      _notice = _player.current > _shown
          ? 'Connexion faible : passage en $quality'
          : 'Connexion rétablie : retour en $quality';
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
          title: const Text('Qualité'),
          children: [
            option('Auto : baisse si la connexion faiblit', 0, automatic: true),
            for (final (i, _) in _versions.indexed)
              option('Toujours ${_quality(i)}', i, automatic: false),
          ],
        );
      },
    );
    if (chosen case (final index, final automatic) when mounted) {
      _player.choose(index, automatic: automatic);
    }
  }

  void _showBanner() {
    _hideTimer?.cancel();
    _hideTimer = Timer(_bannerDuration, () {
      if (_details || _player.paused) return;
      _screenFocus.requestFocus();
      setState(() => _banner = false);
    });
    if (_banner) return;
    setState(() => _banner = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _pauseFocus.requestFocus();
    });
  }

  /// Bandeau caché : la première touche le montre, sans rien déclencher.
  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is KeyUpEvent) return KeyEventResult.ignored;
    if (event.logicalKey == LogicalKeyboardKey.mediaPlayPause) {
      if (event is KeyDownEvent) _player.togglePause();
      _showBanner();
      return KeyEventResult.handled;
    }
    if (event.logicalKey == LogicalKeyboardKey.goBack ||
        event.logicalKey == LogicalKeyboardKey.escape) {
      return KeyEventResult.ignored;
    }
    final wasHidden = !_banner;
    _showBanner();
    return wasHidden ? KeyEventResult.handled : KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final session = _player.session;
    return Scaffold(
      backgroundColor: Colors.black,
      body: Focus(
        focusNode: _screenFocus,
        autofocus: true,
        onKeyEvent: _onKey,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: _showBanner,
          child: session == null
              ? const SizedBox.expand()
              : Stack(
                  fit: StackFit.expand,
                  children: [
                    ExcludeFocus(
                      child: Video(
                        key: ObjectKey(session),
                        controller: session.video,
                        controls: null,
                        // L'écran ferme et rouvre lui-même le flux.
                        pauseUponEnteringBackgroundMode: false,
                      ),
                    ),
                    ListenableBuilder(
                      listenable: session,
                      builder: (context, _) => SafeArea(
                        child: Stack(
                          children: [
                            if (_status(session) case final status?)
                              Center(child: _StatusCard(status)),
                            if (_notice case final notice?)
                              Align(
                                alignment: Alignment.topLeft,
                                child: Padding(
                                  padding: const EdgeInsets.all(20),
                                  child: _StatusCard(notice),
                                ),
                              ),
                            if (_details)
                              Align(
                                alignment: Alignment.topRight,
                                child: _Details(session, _player),
                              ),
                            if (_banner)
                              Align(
                                alignment: Alignment.bottomCenter,
                                child: _buildBanner(session),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }

  String? _status(LiveSession session) {
    if (_player.failed) return 'Le lecteur n’a pas pu démarrer.';
    if (!session.waiting) return null;
    return switch (session.relayStatus) {
      RelayStatus.refused
          when session.httpCode == 401 || session.httpCode == 403 =>
        'Le serveur refuse la connexion (erreur ${session.httpCode}).\n'
            'Ton abonnement est peut-être déjà utilisé sur un autre appareil. '
            'Nouvel essai…',
      RelayStatus.refused =>
        'La chaîne ne répond pas (erreur ${session.httpCode}). Nouvel essai…',
      RelayStatus.interrupted => 'Connexion coupée. Nouvel essai…',
      RelayStatus.connecting => 'Connexion…',
      RelayStatus.streaming =>
        'Mise en réserve : ${session.stats.reserve.round()} s',
    };
  }

  Widget _buildBanner(LiveSession session) => Container(
    width: double.infinity,
    padding: const EdgeInsets.fromLTRB(32, 40, 32, 24),
    decoration: const BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Colors.transparent, Color(0xE6000000)],
      ),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      spacing: 12,
      children: [
        Text(
          _versions[_player.current].name,
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        Row(
          spacing: 12,
          children: [
            SizedBox(
              width: 160,
              child: LinearProgressIndicator(
                value: (session.stats.reserve / session.policy.target).clamp(
                  0,
                  1,
                ),
              ),
            ),
            Text('Réserve ${session.stats.reserve.round()} s'),
          ],
        ),
        Wrap(
          spacing: 12,
          runSpacing: 8,
          children: [
            _button(
              _player.paused ? 'Reprendre' : 'Pause',
              _player.togglePause,
              focusNode: _pauseFocus,
            ),
            ListenableBuilder(
              listenable: widget.favorites,
              builder: (_, _) => _button(
                widget.favorites.contains(widget.channel)
                    ? '★ Favori'
                    : '☆ Ajouter aux favoris',
                () => unawaited(widget.favorites.toggle(widget.channel)),
              ),
            ),
            if (_versions.length > 1)
              _button(
                _player.automatic
                    ? 'Qualité : Auto (${_quality(_player.current)})'
                    : 'Qualité : ${_quality(_player.current)}',
                () => unawaited(_chooseQuality()),
              ),
            _button(
              _details ? 'Masquer les détails' : 'Détails',
              () => setState(() => _details = !_details),
            ),
            if (Theme.of(context).platform == TargetPlatform.android)
              _button('Image : ${_player.output.label}', _player.toggleOutput),
          ],
        ),
      ],
    ),
  );

  Widget _button(
    String label,
    VoidCallback onPressed, {
    FocusNode? focusNode,
  }) => FilledButton.tonal(
    focusNode: focusNode,
    style: ButtonStyle(
      side: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.focused)
            ? const BorderSide(color: Colors.white, width: 3)
            : null,
      ),
    ),
    onPressed: () {
      onPressed();
      _showBanner();
    },
    child: Text(label),
  );
}

class _StatusCard extends StatelessWidget {
  const _StatusCard(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Container(
    constraints: const BoxConstraints(maxWidth: 520),
    padding: const EdgeInsets.all(20),
    decoration: BoxDecoration(
      color: Colors.black87,
      borderRadius: BorderRadius.circular(12),
    ),
    child: Text(
      text,
      textAlign: TextAlign.center,
      style: Theme.of(context).textTheme.titleMedium,
    ),
  );
}

class _Details extends StatelessWidget {
  const _Details(this.session, this.player);

  final LiveSession session;
  final LivePlayer player;

  @override
  Widget build(BuildContext context) {
    final stats = session.stats;
    final rows = {
      'Image': stats.size,
      'Format': stats.codec,
      'Décodeur': switch (stats.decoder) {
        'no' => 'processeur (lent)',
        '' => '',
        final chip => 'puce ($chip)',
      },
      'Affichage': '${session.output.label} (${stats.display})',
      'Images perdues': '${stats.droppedFrames}',
      'Débit reçu': '${stats.receivedMbps.toStringAsFixed(1)} Mb/s',
      'Débit vidéo': '${stats.streamMbps.toStringAsFixed(1)} Mb/s',
      'Réserve': '${stats.reserve.toStringAsFixed(1)} s',
      'Réserve max.': '${session.maxBytes ~/ (1024 * 1024)} Mo',
      'Vitesse': '${stats.speed}×',
      'Reconnexions': '${session.reconnections}',
      'Gels': '${player.freezes}',
      'Bascules': '${player.switches}',
    };
    return Container(
      margin: const EdgeInsets.all(20),
      padding: const EdgeInsets.all(16),
      width: 360,
      color: Colors.black87,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final MapEntry(:key, :value) in rows.entries)
            Row(
              children: [
                Expanded(child: Text(key)),
                Text(value.isEmpty ? '–' : value),
              ],
            ),
          if (session.decoderMessage case final message?)
            Text(message, maxLines: 3, overflow: TextOverflow.ellipsis),
        ],
      ),
    );
  }
}
