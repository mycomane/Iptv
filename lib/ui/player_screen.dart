import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:media_kit_video/media_kit_video.dart';

import '../favorites/favorites.dart';
import '../playback/device_memory.dart';
import '../playback/live_relay.dart';
import '../playback/live_session.dart';
import '../playback/reserve_policy.dart';
import '../xtream/models.dart';

class PlayerScreen extends StatefulWidget {
  const PlayerScreen({
    super.key,
    required this.channel,
    required this.source,
    required this.favorites,
  });

  final LiveChannel channel;
  final Favorites favorites;

  /// Contient les identifiants : ne jamais l'afficher.
  final Uri source;

  @override
  State<PlayerScreen> createState() => _PlayerScreenState();
}

class _PlayerScreenState extends State<PlayerScreen>
    with WidgetsBindingObserver {
  static const _bannerDuration = Duration(seconds: 5);

  final _screenFocus = FocusNode(debugLabel: 'lecteur');
  final _pauseFocus = FocusNode(debugLabel: 'pause');

  LiveSession? _session;
  int _opening = 0;
  static const _stableSeconds = 60;
  int _chipFailures = 0;
  VideoOutput _output = defaultTargetPlatform == TargetPlatform.android
      ? VideoOutput.direct
      : VideoOutput.standard;
  bool _banner = false;
  bool _details = false;
  bool _paused = false;
  String? _error;
  Timer? _hideTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersive));
    unawaited(_open());
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _showBanner();
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _hideTimer?.cancel();
    _close();
    _pauseFocus.dispose();
    _screenFocus.dispose();
    unawaited(SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge));
    super.dispose();
  }

  /// En arrière-plan, on libère la connexion : l'abonnement n'en permet
  /// souvent qu'une, et un autre appareil peut en avoir besoin.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) setState(_close);
    if (state == AppLifecycleState.resumed && _session == null) {
      unawaited(_open());
    }
  }

  void _close() {
    _opening++;
    _session?.dispose();
    _session = null;
  }

  Future<void> _open() async {
    _close();
    final opening = _opening;
    try {
      final maxBytes = ReservePolicy.maxBytes(await availableMemory());
      if (!mounted || opening != _opening) return;
      final session = LiveSession(
        source: widget.source,
        maxBytes: maxBytes,
        output: _output,
      );
      session.addListener(() {
        if (!session.undecodable) return;
        // Pas dans la foulée : on ne peut pas fermer la session pendant
        // qu'elle avertit ses écouteurs.
        scheduleMicrotask(() {
          if (mounted && identical(session, _session)) _recover(session);
        });
      });
      setState(() {
        _session = session;
        _paused = false;
        _error = null;
      });
      await session.start();
    } on Object {
      if (!mounted || opening != _opening) return;
      setState(() => _error = 'Le lecteur n’a pas pu démarrer.');
    }
  }

  void _showBanner() {
    _hideTimer?.cancel();
    _hideTimer = Timer(_bannerDuration, () {
      if (_details || _paused) return;
      _screenFocus.requestFocus();
      setState(() => _banner = false);
    });
    if (_banner) return;
    setState(() => _banner = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _pauseFocus.requestFocus();
    });
  }

  void _togglePause() {
    final session = _session;
    if (session == null) return;
    setState(() => _paused = !_paused);
    unawaited(_paused ? session.player.pause() : session.player.play());
  }

  /// Une panne passagère de la puce : on rouvre la chaîne telle quelle. Si la
  /// puce n'y arrive pas, ou retombe aussitôt, on passe à l'affichage standard.
  void _recover(LiveSession session) {
    if (session.decodedSeconds >= _stableSeconds) _chipFailures = 0;
    _chipFailures++;
    if (session.decodedSeconds > 0 && _chipFailures < 2) {
      unawaited(_open());
    } else {
      _toggleOutput();
    }
  }

  void _toggleOutput() {
    _chipFailures = 0;
    _output = _output == VideoOutput.standard
        ? VideoOutput.direct
        : VideoOutput.standard;
    unawaited(_open());
  }

  /// Bandeau caché : la première touche le montre, sans rien déclencher.
  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is KeyUpEvent) return KeyEventResult.ignored;
    if (event.logicalKey == LogicalKeyboardKey.mediaPlayPause) {
      if (event is KeyDownEvent) _togglePause();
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
    final session = _session;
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
                            if (_details)
                              Align(
                                alignment: Alignment.topRight,
                                child: _Details(session),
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
    if (_error case final error?) return error;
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
          widget.channel.name,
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
              _paused ? 'Reprendre' : 'Pause',
              _togglePause,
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
            _button(
              _details ? 'Masquer les détails' : 'Détails',
              () => setState(() => _details = !_details),
            ),
            if (Theme.of(context).platform == TargetPlatform.android)
              _button('Image : ${_output.label}', _toggleOutput),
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
  const _Details(this.session);

  final LiveSession session;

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
      'Gels': '${session.freezes}',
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
