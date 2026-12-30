import '../lang.dart';

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:media_kit/media_kit.dart';

import '../cast/cast_devices.dart';
import '../cast/cast_target.dart';
import '../cast/film_caster.dart';
import '../playback/device_memory.dart';
import '../playback/film_player.dart';
import '../playback/floating_window.dart';
import '../playback/journal.dart';
import '../playback/playback_session.dart';
import '../playback/reserve_policy.dart';
import '../vod/models.dart';
import '../vod/my_list.dart';
import '../vod/vod_catalog.dart';
import '../vod/watching.dart';
import '../xtream/client.dart';
import 'cast_ui.dart';
import 'focus_tile.dart';
import 'player_frame.dart';
import 'title_actions.dart';

/// Ferme l'écran de [context], avec ce qui est ouvert par-dessus : le titre
/// peut finir pendant qu'on choisit une télé ou une langue.
void leaveScreen(BuildContext context) {
  final route = ModalRoute.of(context);
  if (route == null || !route.isActive) return;
  Navigator.of(context)
    ..popUntil((r) => r == route)
    ..pop();
}

/// Lecture d'un film ou d'un épisode. Reprend où on était, retient la position,
/// et enchaîne sur l'épisode suivant.
class FilmScreen extends StatefulWidget {
  const FilmScreen({
    super.key,
    required this.item,
    required this.client,
    required this.catalog,
    required this.watching,
    required this.myList,
    this.fromStart = false,
  });

  final VodItem item;
  final XtreamClient client;
  final VodCatalog catalog;
  final Watching watching;
  final MyList myList;
  final bool fromStart;

  @override
  State<FilmScreen> createState() => _FilmScreenState();
}

class _FilmScreenState extends State<FilmScreen> with WidgetsBindingObserver {
  static const _saveEvery = Duration(seconds: 10);
  static const _noticeDuration = Duration(seconds: 5);
  static const _back = Duration(seconds: -10);
  static const _forward = Duration(seconds: 30);

  late final _player = FilmPlayer(
    output: defaultTargetPlatform == TargetPlatform.android
        ? VideoOutput.direct
        : VideoOutput.standard,
    onEvent: (message) => Journal.instance.add(_item.label, message),
    onFinished: _onFinished,
  );
  late final _floating = FloatingWindow(
    live: false,
    onPlaying: (playing) {
      if (playing == _player.paused) _player.togglePause();
    },
    onSkip: _player.seekBy,
    onClosed: _leave,
    onRedrawn: _player.redrawn,
  );
  late final _caster = FilmCaster.onDevice(
    onEvent: (message) => Journal.instance.add(_item.label, message),
    onFinished: _onFinished,
  );

  /// La télé qui montre ce titre.
  CastTarget? _tv;
  late VodItem _item = widget.item;
  SeriesDetails? _series;
  Timer? _saveTimer;
  Timer? _noticeTimer;
  String? _notice;
  bool _saved = false;
  StreamSubscription<bool>? _list;
  StreamSubscription<Tracks>? _tracks;
  PlaybackSession? _tracked;

  /// Langues choisies, gardées d'un épisode à l'autre.
  String? _audio;
  String? _subtitle;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _player.addListener(_onPlayer);
    _floating.addListener(_onPlayer);
    _caster.addListener(_onCast);
    _list = widget.myList
        .contains(widget.item.title)
        .listen((saved) => setState(() => _saved = saved));
    _saveTimer = Timer.periodic(_saveEvery, (_) => _save());
    unawaited(_open(widget.item, fromStart: widget.fromStart));
    if (widget.item.episode != null) unawaited(_loadSeries());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _saveTimer?.cancel();
    _noticeTimer?.cancel();
    unawaited(_list?.cancel());
    unawaited(_tracks?.cancel());
    _save();
    _caster.dispose();
    _floating.dispose();
    _player.dispose();
    super.dispose();
  }

  void _leave() {
    _save();
    _player.close();
  }

  Future<void> _onBackground() async {
    // La télé continue; c'est l'iPhone qui lui sert la vidéo.
    if (_tv != null || await _floating.holds() || !mounted) return;
    // Revenu entre-temps ?
    final state = WidgetsBinding.instance.lifecycleState;
    if (state != AppLifecycleState.resumed) _leave();
  }

  /// Dans la petite fenêtre d'Android, l'appli est visible sans être active.
  bool _visible(AppLifecycleState state) =>
      state == AppLifecycleState.resumed ||
      state == AppLifecycleState.inactive && _floating.shrunk;

  /// En arrière-plan, on libère la connexion, comme pour le direct. Sauf si
  /// l'image continue dans la petite fenêtre.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) unawaited(_onBackground());
    if (_visible(state) && _player.session == null && _tv == null) {
      unawaited(_player.reopen());
    }
  }

  Future<void> _loadSeries() async {
    final sheet = await widget.catalog.seriesSheet(widget.item.title.id);
    if (mounted) setState(() => _series = sheet);
  }

  Uri _uri(VodItem item) => switch (item.episode) {
    final episode? => widget.client.episodeUri(episode),
    null => widget.client.movieUri(item.title),
  };

  Future<void> _sendToTv() async {
    final target = await chooseTv(context);
    if (target == null || !mounted) return;
    final player = _player.session?.player;
    final sounds = player == null
        ? <AudioTrack>[]
        : _real(player.state.tracks.audio, (t) => t.id);
    final audio = player == null
        ? 0
        : sounds.indexOf(player.state.track.audio).clamp(0, sounds.length);
    // Pas encore d'image : on garde la reprise prévue.
    final (from, length) = (_player.position, _player.duration);
    _save();
    setState(() => _tv = target);
    _player.close();
    await _floating.suspend();
    if (mounted) await _cast(target, from, length, audio: audio);
  }

  Future<void> _cast(
    CastTarget target,
    Duration from,
    Duration length, {
    int audio = 0,
  }) => _caster.start(
    target,
    _uri(_item),
    plainName(_item.title.name),
    from: from,
    length: length,
    audio: audio,
  );

  /// La télé s'arrête : l'image revient ici, au même endroit.
  void _onCast() {
    if (!mounted) return;
    setState(() {});
    if (_tv == null || _caster.active) return;
    _tv = null;
    unawaited(_floating.resume());
    unawaited(_backHere(_caster.position, _caster.duration));
  }

  Future<void> _backHere(Duration at, Duration duration) async {
    if (duration > Duration.zero) {
      await widget.watching.save(_item, at, duration);
    }
    final maxBytes = ReservePolicy.maxBytes(await availableMemory());
    if (!mounted || _tv != null) return;
    final state = WidgetsBinding.instance.lifecycleState;
    if (state == null || state == AppLifecycleState.resumed) {
      await _player.open(_uri(_item), at, maxBytes);
    }
  }

  Future<void> _open(VodItem item, {bool fromStart = false}) async {
    final last = fromStart ? null : await widget.watching.last(item);
    final maxBytes = ReservePolicy.maxBytes(await availableMemory());
    if (!mounted) return;
    setState(() => _item = item);
    final startAt = last?.resumeAt ?? Duration.zero;
    if (startAt > Duration.zero) {
      _show(tr('Reprise à ${clock(startAt)}', 'Resuming at ${clock(startAt)}'));
    }
    if (_tv case final tv?) return _cast(tv, startAt, Duration.zero);
    await _player.open(_uri(item), startAt, maxBytes);
  }

  void _onPlayer() {
    if (!mounted) return;
    setState(() {});
    _floating.update(
      // Flux fermé : le son est rendu aux autres applis.
      paused: _player.paused || _player.session == null,
      position: _player.position,
      duration: _player.duration,
    );
    final session = _player.session;
    if (session == null || identical(session, _tracked)) return;
    _tracked = session;
    unawaited(_tracks?.cancel());
    _tracks = session.player.stream.tracks.listen(
      (tracks) => _applyLanguages(session.player, tracks),
    );
  }

  void _applyLanguages(Player player, Tracks tracks) {
    if (_audio case final wanted?) {
      final track = tracks.audio.where((t) => t.language == wanted).firstOrNull;
      if (track != null) unawaited(player.setAudioTrack(track));
    }
    if (_subtitle case final wanted?) {
      final track = wanted.isEmpty
          ? SubtitleTrack.no()
          : tracks.subtitle.where((t) => t.language == wanted).firstOrNull;
      if (track != null) unawaited(player.setSubtitleTrack(track));
    }
  }

  void _save() {
    if (_tv != null) {
      if (_caster.started) {
        unawaited(
          widget.watching.save(_item, _caster.position, _caster.duration),
        );
      }
      return;
    }
    // Avant que l'image parte, la position ne veut rien dire.
    if (!_player.started || _player.duration == Duration.zero) return;
    unawaited(widget.watching.save(_item, _player.position, _player.duration));
  }

  Episode? get _nextEpisode => switch (_item.episode) {
    final e? => _series?.after(e.season, e.number),
    null => null,
  };

  void _onFinished() {
    final duration = _tv == null ? _player.duration : _caster.duration;
    unawaited(widget.watching.save(_item, duration, duration));
    if (_nextEpisode case final next?) {
      _playEpisode(next);
    } else {
      // Rien ne doit réenregistrer l'ancienne position en sortant.
      _tv = null;
      unawaited(_caster.stop());
      _player.close();
      leaveScreen(context);
    }
  }

  void _playEpisode(Episode episode) {
    _player.close();
    _show(
      tr(
        'Épisode suivant : ${episode.label}',
        'Next episode: ${episode.label}',
      ),
    );
    unawaited(_open(VodItem(_item.title, episode)));
  }

  void _show(String notice) {
    _noticeTimer?.cancel();
    _noticeTimer = Timer(_noticeDuration, () => setState(() => _notice = null));
    setState(() => _notice = notice);
  }

  Future<void> _chooseAudio(Player player) async {
    final tracks = _real(player.state.tracks.audio, (t) => t.id);
    final chosen = await _choose('Audio', [
      for (final t in tracks)
        (
          _trackName(t.id, t.title, t.language),
          t,
          t == player.state.track.audio,
        ),
    ]);
    if (chosen == null) return;
    _audio = chosen.language;
    await player.setAudioTrack(chosen);
  }

  Future<void> _chooseSubtitle(Player player) async {
    final tracks = _real(player.state.tracks.subtitle, (t) => t.id);
    final current = player.state.track.subtitle;
    final chosen = await _choose(tr('Sous-titres', 'Subtitles'), [
      (tr('Aucun', 'None'), SubtitleTrack.no(), !tracks.contains(current)),
      for (final t in tracks)
        (_trackName(t.id, t.title, t.language), t, t == current),
    ]);
    if (chosen == null) return;
    _subtitle = chosen.id == 'no' ? '' : chosen.language;
    await player.setSubtitleTrack(chosen);
  }

  Future<T?> _choose<T>(String title, List<(String, T, bool)> options) {
    final anySelected = options.any((o) => o.$3);
    return showDialog<T>(
      context: context,
      builder: (context) => SimpleDialog(
        title: Text(title),
        children: [
          for (final (i, (label, value, selected)) in options.indexed)
            FocusTile(
              label: label,
              selected: selected,
              autofocus: selected || (!anySelected && i == 0),
              onPressed: () => Navigator.of(context).pop(value),
            ),
        ],
      ),
    );
  }

  /// Sans les choix « auto » et « no » que media_kit ajoute en tête.
  static List<T> _real<T>(List<T> tracks, String Function(T) id) => [
    for (final t in tracks)
      if (id(t) != 'auto' && id(t) != 'no') t,
  ];

  static Map<String, String> get _languages => {
    'fr': tr('Français', 'French'),
    'fre': tr('Français', 'French'),
    'fra': tr('Français', 'French'), //
    'en': tr('Anglais', 'English'), 'eng': tr('Anglais', 'English'),
    'es': tr('Espagnol', 'Spanish'), 'spa': tr('Espagnol', 'Spanish'),
    'de': tr('Allemand', 'German'),
    'ger': tr('Allemand', 'German'),
    'deu': tr('Allemand', 'German'),
    'it': tr('Italien', 'Italian'), 'ita': tr('Italien', 'Italian'),
    'pt': tr('Portugais', 'Portuguese'), 'por': tr('Portugais', 'Portuguese'),
    'ar': tr('Arabe', 'Arabic'), 'ara': tr('Arabe', 'Arabic'),
    'ja': tr('Japonais', 'Japanese'), 'jpn': tr('Japonais', 'Japanese'),
  };

  static String _trackName(String id, String? title, String? language) {
    final name = _languages[language] ?? language;
    return switch ((name, title)) {
      (final name?, final title?) => '$name ($title)',
      (final name?, null) => name,
      (null, final title?) => title,
      _ => tr('Piste $id', 'Track $id'),
    };
  }

  @override
  Widget build(BuildContext context) {
    if (_tv != null) {
      final next = _nextEpisode;
      return CastView(
        caster: _caster,
        title: [plainName(_item.title.name), ?_item.episode?.label].join(' · '),
        onNext: next == null
            ? null
            : () {
                _save();
                _playEpisode(next);
              },
      );
    }
    final player = _player.session?.player;
    final next = _nextEpisode;
    return PlayerFrame(
      session: _player.session,
      subject: _item.episode == null
          ? tr('Le film', 'The movie')
          : tr('L’épisode', 'The episode'),
      failed: _player.failed,
      paused: _player.paused,
      onTogglePause: () {
        _player.togglePause();
        _save();
      },
      notice: _notice,
      output: _player.output,
      onToggleOutput: _player.toggleOutput,
      floating: _floating,
      onSeek: (direction) => _player.seekBy(direction < 0 ? _back : _forward),
      onNext: next == null
          ? null
          : () {
              _save();
              _playEpisode(next);
            },
      counters: {
        tr('Gels', 'Freezes'): '${_player.freezes}',
        if (_player.screen.summary case final rate when rate != '')
          tr('Écran', 'Screen'): rate,
      },
      actions: [
        // Le même signe que sur la fiche.
        (
          icon: _saved ? Icons.check : Icons.add,
          label: _saved
              ? tr('Retirer de Ma liste', 'Remove from My List')
              : tr('Ajouter à Ma liste', 'Add to My List'),
          onPressed: () => unawaited(widget.myList.toggle(_item.title)),
        ),
        if (CastDevices.supported)
          (
            icon: Icons.cast,
            label: tr('Envoyer à la télé', 'Send to TV'),
            onPressed: () => unawaited(_sendToTv()),
          ),
        if (player != null) ...[
          if (_real(player.state.tracks.audio, (t) => t.id).length > 1)
            (
              icon: Icons.record_voice_over_outlined,
              label: 'Audio',
              onPressed: () => unawaited(_chooseAudio(player)),
            ),
          if (_real(player.state.tracks.subtitle, (t) => t.id).isNotEmpty)
            (
              icon: Icons.closed_caption_outlined,
              label: tr('Sous-titres', 'Subtitles'),
              onPressed: () => unawaited(_chooseSubtitle(player)),
            ),
        ],
      ],
      info: _info,
    );
  }

  Widget _info(PlaybackSession session) {
    final texts = Theme.of(context).textTheme;
    final total = _player.duration.inMilliseconds;
    final at = _player.position.inMilliseconds;
    final ahead = at + session.stats.reserve * 1000;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          plainName(_item.title.name),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: texts.titleLarge,
        ),
        if (_item.episode case final episode?)
          Text(
            [
              episode.label,
              ?SeriesDetails.cleanTitle(episode.title),
            ].join(' · '),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        Row(
          spacing: 12,
          children: [
            Text(clock(_player.position)),
            Expanded(
              // Au doigt seulement : à la manette, il retiendrait le focus.
              child: ExcludeFocus(
                child: Slider(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  value: total == 0 ? 0 : (at / total).clamp(0, 1),
                  secondaryTrackValue: total == 0
                      ? 0
                      : (ahead / total).clamp(0, 1),
                  onChanged: total == 0
                      ? null
                      : (v) => _player.seekTo(_player.duration * v),
                ),
              ),
            ),
            Text(clock(_player.duration)),
          ],
        ),
      ],
    );
  }
}

/// « 1:02:03 » ou « 42:10 ».
String clock(Duration d) {
  String two(int n) => '$n'.padLeft(2, '0');
  final minutes = d.inMinutes.remainder(60);
  final seconds = two(d.inSeconds.remainder(60));
  return d.inHours > 0
      ? '${d.inHours}:${two(minutes)}:$seconds'
      : '$minutes:$seconds';
}

/// « 1 h 42 » ou « 38 min ».
String spoken(Duration d) => d.inHours > 0
    ? '${d.inHours} h ${'${d.inMinutes.remainder(60)}'.padLeft(2, '0')}'
    : '${d.inMinutes} min';
