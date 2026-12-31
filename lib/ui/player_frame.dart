import '../lang.dart';

import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:media_kit_video/media_kit_video.dart';

import '../playback/floating_window.dart';
import '../playback/playback_session.dart';
import '../playback/relay.dart';
import '../version.dart';
import 'player_button.dart';
import 'touch.dart';

typedef PlayerAction = ({IconData icon, String label, VoidCallback onPressed});

/// Cadre commun au direct et aux films : l'image, l'état de la connexion, et un
/// bandeau qui se cache tout seul.
class PlayerFrame extends StatefulWidget {
  const PlayerFrame({
    super.key,
    required this.session,
    required this.subject,
    required this.failed,
    required this.paused,
    required this.onTogglePause,
    required this.info,
    required this.actions,
    required this.output,
    required this.onToggleOutput,
    this.floating,
    this.counters = const {},
    this.notice,
    this.onSeek,
    this.onNext,
  });

  final PlaybackSession? session;

  /// « La chaîne », « Le film » : sujet des messages d'erreur.
  final String subject;
  final bool failed;
  final bool paused;
  final VoidCallback onTogglePause;

  /// Haut du bandeau : titre, réserve ou position.
  final Widget Function(PlaybackSession session) info;

  /// Boutons de droite, avant « Détails ».
  final List<PlayerAction> actions;
  final VideoOutput output;
  final VoidCallback onToggleOutput;
  final FloatingWindow? floating;

  /// Lignes ajoutées aux détails.
  final Map<String, String> counters;
  final String? notice;

  /// Reçoit -1 ou 1 quand on recule ou avance à la manette. Nul en direct.
  final void Function(int direction)? onSeek;

  /// Passe à l'épisode suivant, s'il y en a un.
  final VoidCallback? onNext;

  @override
  State<PlayerFrame> createState() => _PlayerFrameState();
}

class _PlayerFrameState extends State<PlayerFrame> {
  static const _bannerDuration = Duration(seconds: 5);

  final _screenFocus = FocusNode(
    debugLabel: 'lecteur',
    // Il couvre tout l'écran : les flèches le prendraient pour un bouton.
    skipTraversal: true,
  );
  final _pauseFocus = FocusNode(debugLabel: 'pause');
  bool _banner = false;
  bool _details = false;

  /// L'image remplit l'écran, quitte à perdre un peu de haut et de bas.
  bool _filled = false;

  /// Couchée avec le bouton : tenir le téléphone debout ne la relève pas.
  bool _wide = false;
  Timer? _hideTimer;

  /// Android a rapetissé l'appli dans la petite fenêtre.
  bool _shrunk = false;

  @override
  void initState() {
    super.initState();
    widget.session?.addListener(_onSession);
    widget.floating?.addListener(_onFloating);
    turnScreen(ScreenTurn.free);
    unawaited(SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersive));
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _showBanner();
    });
  }

  /// Un nouveau flux redessine les boutons : la manette doit garder prise.
  @override
  void didUpdateWidget(PlayerFrame old) {
    super.didUpdateWidget(old);
    if (identical(old.session, widget.session)) return;
    old.session?.removeListener(_onSession);
    widget.session?.addListener(_onSession);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !(ModalRoute.of(context)?.isCurrent ?? true)) return;
      final focused = FocusManager.instance.primaryFocus;
      if (focused is FocusScopeNode || !_screenFocus.hasFocus) {
        _screenFocus.requestFocus();
      }
      if (_banner && widget.session != null && _screenFocus.hasPrimaryFocus) {
        _pauseFocus.requestFocus();
      }
    });
  }

  void _onSession() => widget.floating?.shape(widget.session?.stats.size ?? '');

  void _onFloating() {
    final shrunk = widget.floating?.shrunk ?? false;
    if (shrunk == _shrunk) return;
    // Un choix de qualité ou de sous-titres resté ouvert cacherait l'image.
    if (shrunk) {
      final screen = ModalRoute.of(context);
      Navigator.of(context).popUntil((route) => route == screen);
    }
    setState(() => _shrunk = shrunk);
    _placeSubtitles();
  }

  @override
  void dispose() {
    widget.session?.removeListener(_onSession);
    widget.floating?.removeListener(_onFloating);
    _hideTimer?.cancel();
    _pauseFocus.dispose();
    _screenFocus.dispose();
    unawaited(SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge));
    turnScreen(ScreenTurn.upright);
    super.dispose();
  }

  void _showBanner({bool focusButtons = true}) {
    _hideTimer?.cancel();
    _hideTimer = Timer(_bannerDuration, () {
      if (_details || widget.paused) return;
      _screenFocus.requestFocus();
      _setBanner(false);
    });
    final wasHidden = !_banner;
    if (wasHidden) _setBanner(true);
    if (focusButtons && (wasHidden || _screenFocus.hasPrimaryFocus)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _pauseFocus.requestFocus();
      });
    }
  }

  /// Au doigt, toucher l'image cache aussi le bandeau.
  void _onTap() {
    if (!touchOnly || !_banner || widget.paused) return _showBanner();
    _hideTimer?.cancel();
    _setBanner(false);
  }

  /// Les sous-titres montent au-dessus du bandeau.
  EdgeInsets get _subtitlePadding => EdgeInsets.fromLTRB(
    16,
    0,
    16,
    _shrunk
        ? 4
        : !_banner
        ? 24
        : _upright
        ? 250
        : 176,
  );

  /// Téléphone tenu debout : les boutons ne tiennent pas sur une rangée.
  bool get _upright {
    final size = MediaQuery.sizeOf(context);
    return size.width < size.height;
  }

  void _setWide(bool wide) {
    setState(() => _wide = wide);
    turnScreen(wide ? ScreenTurn.wide : ScreenTurn.free);
  }

  void _setBanner(bool shown) {
    setState(() => _banner = shown);
    _placeSubtitles();
  }

  void _placeSubtitles() {
    if (widget.session case final session?) {
      GlobalObjectKey<VideoState>(session).currentState
          ?.setSubtitleViewPadding(_subtitlePadding);
    }
  }

  void _seek(int direction) {
    widget.onSeek!(direction);
    _showBanner(focusButtons: false);
  }

  /// Bandeau caché : gauche et droite reculent et avancent dans un film; toute
  /// autre touche montre le bandeau, sans rien déclencher.
  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is KeyUpEvent) return KeyEventResult.ignored;
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.goBack || key == LogicalKeyboardKey.escape) {
      return KeyEventResult.ignored;
    }
    if (key == LogicalKeyboardKey.mediaPlayPause ||
        key == LogicalKeyboardKey.mediaPlay && widget.paused ||
        key == LogicalKeyboardKey.mediaPause && !widget.paused) {
      if (event is KeyDownEvent) widget.onTogglePause();
      _showBanner();
      return KeyEventResult.handled;
    }
    if (widget.onSeek != null) {
      final onScreen = _screenFocus.hasPrimaryFocus;
      if (key == LogicalKeyboardKey.mediaRewind ||
          onScreen && key == LogicalKeyboardKey.arrowLeft) {
        _seek(-1);
        return KeyEventResult.handled;
      }
      if (key == LogicalKeyboardKey.mediaFastForward ||
          onScreen && key == LogicalKeyboardKey.arrowRight) {
        _seek(1);
        return KeyEventResult.handled;
      }
    }
    final inButtons = _banner && !_screenFocus.hasPrimaryFocus;
    _showBanner();
    return inButtons ? KeyEventResult.ignored : KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final session = widget.session;
    if (session == null) return _screen(null, Colors.black);
    return ValueListenableBuilder(
      valueListenable: session.video.id,
      // L'image joue sous l'interface : on la laisse voir à travers.
      builder: (context, _, _) => _screen(
        session,
        session.ownLayer ? Colors.transparent : Colors.black,
      ),
    );
  }

  Widget _screen(PlaybackSession? session, Color background) {
    return Scaffold(
      backgroundColor: background,
      body: Focus(
        focusNode: _screenFocus,
        autofocus: true,
        onKeyEvent: _onKey,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: _onTap,
          child: session == null
              ? const SafeArea(
                  child: Align(
                    alignment: Alignment.topLeft,
                    child: ScreenBack(),
                  ),
                )
              : Stack(
                  fit: StackFit.expand,
                  children: [
                    ExcludeFocus(
                      child: Video(
                        key: GlobalObjectKey<VideoState>(session),
                        controller: session.video,
                        controls: null,
                        // Le fond de l'écran suffit.
                        fill: Colors.transparent,
                        fit: _filled && !_upright
                            ? BoxFit.cover
                            : BoxFit.contain,
                        subtitleViewConfiguration: SubtitleViewConfiguration(
                          padding: _subtitlePadding,
                        ),
                        // L'écran ferme et rouvre lui-même le flux.
                        pauseUponEnteringBackgroundMode: false,
                      ),
                    ),
                    ListenableBuilder(
                      listenable: session,
                      builder: (context, _) => _shrunk
                          ? _small(session)
                          : Stack(
                              children: [
                                if (_status(session) case final status?)
                                  SafeArea(
                                    child: Center(child: _StatusCard(status)),
                                  ),
                                if (widget.notice case final notice?)
                                  SafeArea(
                                    child: Align(
                                      alignment: Alignment.topLeft,
                                      child: Padding(
                                        padding: EdgeInsets.fromLTRB(
                                          touchOnly ? 64 : 20,
                                          20,
                                          20,
                                          20,
                                        ),
                                        child: _StatusCard(notice),
                                      ),
                                    ),
                                  ),
                                if (_details)
                                  SafeArea(
                                    child: Align(
                                      alignment: Alignment.topRight,
                                      child: _Details(session, widget.counters),
                                    ),
                                  ),
                                if (_banner)
                                  Align(
                                    // Un message ou les détails qui arrivent avant
                                    // lui ne doivent pas le refaire.
                                    key: const ValueKey('bandeau'),
                                    alignment: Alignment.bottomCenter,
                                    child: Listener(
                                      onPointerDown: (_) => _showBanner(),
                                      child: _buildBanner(session),
                                    ),
                                  ),
                                // Toujours là si rien ne joue : il faut pouvoir
                                // sortir d'une chaîne morte.
                                if (_banner || session.waiting)
                                  const SafeArea(
                                    child: Align(
                                      alignment: Alignment.topLeft,
                                      child: ScreenBack(),
                                    ),
                                  ),
                              ],
                            ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }

  /// Dans la petite fenêtre, Android met lui-même ses boutons.
  Widget _small(PlaybackSession session) => Center(
    child: widget.failed
        ? const Icon(Icons.error_outline)
        : session.waiting
        ? const CircularProgressIndicator()
        : null,
  );

  String? _status(PlaybackSession session) {
    if (widget.failed) {
      return tr(
        'Le lecteur n’a pas pu démarrer.',
        'The player couldn’t start.',
      );
    }
    if (widget.floating?.open ?? false) {
      return tr(
        'L’image est dans la petite fenêtre.',
        'The picture is in the small window.',
      );
    }
    if (!session.waiting) return null;
    return switch (session.relayStatus) {
      RelayStatus.refused
          when session.httpCode == 401 || session.httpCode == 403 =>
        tr(
          'Le serveur refuse la connexion (erreur ${session.httpCode}).\n'
              'Ton abonnement est peut-être déjà utilisé sur un autre appareil. '
              'Nouvel essai…',
          'The server refused the connection (error ${session.httpCode}).\nYour subscription may already be in use on another device. Trying again…',
        ),
      RelayStatus.refused => tr(
        '${widget.subject} ne répond pas (erreur ${session.httpCode}). Nouvel essai…',
        '${widget.subject} isn’t responding (error ${session.httpCode}). Trying again…',
      ),
      RelayStatus.interrupted => tr(
        'Connexion coupée. Nouvel essai…',
        'Connection lost. Trying again…',
      ),
      RelayStatus.connecting => tr('Connexion…', 'Connecting…'),
      RelayStatus.streaming when widget.onSeek != null && session.tooSlow => tr(
        'Connexion trop lente : '
            '${session.stats.receivedMbps.toStringAsFixed(1)} Mb/s reçus, '
            '${session.stats.streamMbps.toStringAsFixed(1)} requis.\n'
            'Mise en réserve : ${session.stats.reserve.round()} s '
            'sur ${session.restartAt}',
        'Connection too slow: ${session.stats.receivedMbps.toStringAsFixed(1)} Mbps received, ${session.stats.streamMbps.toStringAsFixed(1)} needed.\nBuffering: ${session.stats.reserve.round()} s of ${session.restartAt}',
      ),
      // Un film se charge d'un coup : le compte des secondes ne dirait rien.
      RelayStatus.streaming when widget.onSeek != null => tr(
        'Un instant…',
        'One moment…',
      ),
      RelayStatus.streaming => tr(
        'Mise en réserve : ${session.stats.reserve.round()} s',
        'Buffering: ${session.stats.reserve.round()} s',
      ),
    };
  }

  Widget _buildBanner(PlaybackSession session) => Container(
    width: double.infinity,
    // Le dégradé va jusqu'aux bords; les boutons évitent l'encoche.
    padding:
        EdgeInsets.fromLTRB(_upright ? 16 : 32, 40, _upright ? 16 : 32, 24) +
        MediaQuery.paddingOf(context).copyWith(top: 0),
    decoration: const BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        // Assez sombre dès le titre, même sur une image claire.
        colors: [Colors.transparent, Color(0xA6000000), Color(0xE6000000)],
        stops: [0, 0.35, 1],
      ),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      spacing: 12,
      children: [
        widget.info(session),
        if (_upright) ...[
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            spacing: 20,
            children: _controls(),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: _settings(),
          ),
        ] else
          Row(
            spacing: 8,
            children: [..._controls(), const Spacer(), ..._settings()],
          ),
      ],
    ),
  );

  List<Widget> _controls() => [
    if (widget.onSeek case final seek?)
      _button(
        'back',
        Icons.replay_10,
        tr('Reculer de 10 s', 'Back 10 s'),
        () => seek(-1),
        named: false,
      ),
    _button(
      'pause',
      widget.paused ? Icons.play_arrow : Icons.pause,
      widget.paused ? tr('Reprendre', 'Resume') : 'Pause',
      widget.onTogglePause,
      focusNode: _pauseFocus,
      main: true,
      named: false,
    ),
    if (widget.onSeek case final seek?)
      _button(
        'forward',
        Icons.forward_30,
        tr('Avancer de 30 s', 'Forward 30 s'),
        () => seek(1),
        named: false,
      ),
    if (widget.onNext case final next?)
      _button(
        'next',
        Icons.skip_next,
        tr('Épisode suivant', 'Next episode'),
        next,
      ),
  ];

  List<Widget> _settings() => [
    for (final (i, action) in widget.actions.indexed)
      _button(i, action.icon, action.label, action.onPressed),
    if (widget.floating case final floating? when floating.available)
      _button(
        'floating',
        Icons.picture_in_picture_alt,
        tr('Petite fenêtre', 'Small window'),
        () => unawaited(floating.start()),
      ),
    // Un réglage de dépannage : il ne sert qu'avec les détails.
    if (_details && Theme.of(context).platform == TargetPlatform.android)
      _button(
        'image',
        Icons.tv,
        tr('Image : ${widget.output.label}', 'Picture: ${widget.output.label}'),
        widget.onToggleOutput,
      ),
    _button(
      'details',
      _details ? Icons.info : Icons.info_outline,
      _details
          ? tr('Masquer les détails', 'Hide details')
          : tr('Détails', 'Details'),
      () => setState(() => _details = !_details),
    ),
    if (touchOnly && !_upright)
      _button(
        'fill',
        _filled ? Icons.close_fullscreen : Icons.open_in_full,
        _filled
            ? tr('Voir l’image au complet', 'Show the whole picture')
            : tr('Remplir l’écran', 'Fill the screen'),
        () => setState(() => _filled = !_filled),
      ),
    if (touchOnly && (_upright || _wide))
      _button(
        'wide',
        _wide ? Icons.fullscreen_exit : Icons.fullscreen,
        _wide
            ? tr('Quitter le plein écran', 'Exit full screen')
            : tr('Plein écran', 'Full screen'),
        () => _setWide(!_wide),
      ),
  ];

  /// [id] suit le bouton quand son pictogramme change ou qu'un autre arrive à
  /// côté : la manette reste dessus.
  Widget _button(
    Object id,
    IconData icon,
    String label,
    VoidCallback onPressed, {
    FocusNode? focusNode,
    bool main = false,
    bool named = true,
  }) => PlayerButton(
    key: ValueKey(id),
    icon: icon,
    label: label,
    focusNode: focusNode,
    main: main,
    named: named,
    onPressed: () {
      onPressed();
      _showBanner();
    },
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
  const _Details(this.session, this.counters);

  final PlaybackSession session;
  final Map<String, String> counters;

  @override
  Widget build(BuildContext context) {
    final stats = session.stats;
    final rows = {
      'Version': appVersion,
      tr('Image', 'Picture'): stats.size,
      'Format': stats.format,
      tr('Décodeur', 'Decoder'): switch (stats.decoder) {
        'no' => tr('processeur (lent)', 'processor (slow)'),
        '' => '',
        final chip => tr('puce ($chip)', 'chip ($chip)'),
      },
      tr('Affichage', 'Display'):
          '${session.output.label}'
          '${session.ownLayer ? tr(', sans copie', ', no copy') : ''}'
          ' (${stats.display})',
      tr('Images perdues', 'Dropped frames'): tr(
        '${stats.skippedFrames} sautées, ${stats.lostFrames} au décodage',
        '${stats.skippedFrames} skipped, ${stats.lostFrames} decoding',
      ),
      tr('Débit reçu', 'Speed received'): tr(
        '${stats.receivedMbps.toStringAsFixed(1)} Mb/s',
        '${stats.receivedMbps.toStringAsFixed(1)} Mbps',
      ),
      tr('Débit vidéo', 'Video bitrate'): tr(
        '${stats.streamMbps.toStringAsFixed(1)} Mb/s',
        '${stats.streamMbps.toStringAsFixed(1)} Mbps',
      ),
      tr('Réserve', 'Buffer'): '${stats.reserve.toStringAsFixed(1)} s',
      tr('Réserve max.', 'Max. buffer'): tr(
        '${session.maxBytes ~/ (1024 * 1024)} Mo',
        '${session.maxBytes ~/ (1024 * 1024)} MB',
      ),
      tr('Vitesse', 'Speed'): '${stats.speed}×',
      tr('Reconnexions', 'Reconnections'): '${session.reconnections}',
      ...counters,
    };
    // Sur un iPhone couché, le panneau doit finir au-dessus des boutons.
    final low = MediaQuery.sizeOf(context).shortestSide < 500;
    return Container(
      margin: EdgeInsets.all(low ? 8 : 20),
      padding: EdgeInsets.all(low ? 10 : 16),
      width: low ? 280 : 360,
      color: Colors.black87,
      child: DefaultTextStyle.merge(
        style: low ? const TextStyle(fontSize: 11, height: 1.2) : null,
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
      ),
    );
  }
}
