import '../lang.dart';

import 'dart:async';
import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../sheet/title_sheet.dart';
import '../vod/models.dart';
import '../vod/my_list.dart';
import '../vod/vod_catalog.dart';
import 'film_screen.dart';
import 'pictures_screen.dart';
import 'poster_grid.dart';
import 'pressable.dart';
import 'rows.dart';
import 'title_actions.dart';
import 'touch.dart';

/// Fiche d'un titre, avec ce que savent le fournisseur et TMDB. Rien n'attend
/// TMDB : la fiche se complète quand il répond.
class TitlePage extends StatefulWidget {
  const TitlePage({
    super.key,
    required this.title,
    required this.actions,
    required this.info,
    required this.infoDone,
    required this.buttons,
    this.tmdbId,
    this.seasons = 0,
    this.video,
    this.audio,
    this.middle,
  });

  final VodTitle title;
  final TitleActions actions;

  /// Ce que dit le fournisseur, et s'il a fini de répondre.
  final TitleInfo? info;
  final bool infoDone;
  final Widget buttons;
  final int? tmdbId;
  final int seasons;
  final String? video;
  final String? audio;

  /// Sous l'en-tête : les épisodes d'une série.
  final Widget Function(TitleSheet? sheet)? middle;

  @override
  State<TitlePage> createState() => _TitlePageState();
}

class _TitlePageState extends State<TitlePage> {
  static const _maxSimilar = 20;

  /// Plus court, ce n'est pas la durée d'un film.
  static const _shortest = Duration(minutes: 10);

  TitleSheet? _sheet;
  List<AvailableTrend> _similar = const [];
  bool _asked = false;
  bool _wholePlot = false;
  final _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    _askOnce();
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(TitlePage old) {
    super.didUpdateWidget(old);
    _askOnce();
  }

  /// Le fournisseur connaît souvent le numéro TMDB, plus sûr qu'une recherche :
  /// on attend sa réponse.
  void _askOnce() {
    if (_asked || widget.tmdbId == null && !widget.infoDone) return;
    _asked = true;
    unawaited(_load());
  }

  Future<void> _load() async {
    final TitleActions(:sheets, :catalog) = widget.actions;
    final title = widget.title;
    final sheet = await sheets.of(
      title,
      id: widget.tmdbId ?? widget.info?.tmdbId,
    );
    if (!mounted || sheet == null) return;
    setState(() => _sheet = sheet);
    final similar = await catalog.available(
      title.kind,
      sheet.similar,
      limit: _maxSimilar,
    );
    if (mounted) setState(() => _similar = similar);
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final wide = size.width >= 700;
    final sheet = _sheet;
    return Scaffold(
      body: Stack(
        children: [
          RowScreen(
            child: SingleChildScrollView(
              controller: _scroll,
              padding: EdgeInsets.only(
                bottom: 32 + MediaQuery.paddingOf(context).bottom,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Reveal(
                    alignment: 0,
                    child: wide ? _wideHead(size) : _tallHead(size),
                  ),
                  ?widget.middle?.call(sheet),
                  if (sheet != null && sheet.cast.isNotEmpty) _cast(sheet.cast),
                  if (sheet != null && sheet.pictures.isNotEmpty)
                    _pictures(sheet.pictures),
                  if (_similar.isNotEmpty)
                    PosterRow(
                      title: tr(
                        'Titres semblables dans ta liste',
                        'Similar titles in your list',
                      ),
                      posters: [
                        for (final t in _similar)
                          ('${t.id}', widget.actions.trending(context, t)),
                      ],
                    ),
                  _facts(wide),
                ],
              ),
            ),
          ),
          if (touchOnly) _topBar(size),
        ],
      ),
    );
  }

  /// iPhone : la flèche seule sur l'image, puis une barre avec le titre quand le
  /// texte arrive en haut.
  Widget _topBar(Size size) => ListenableBuilder(
    listenable: _scroll,
    builder: (context, back) {
      final offset = _scroll.hasClients ? _scroll.offset : 0.0;
      final shown = ((offset - size.height * 0.3) / 80).clamp(0.0, 1.0);
      final ThemeData(colorScheme: colors, textTheme: texts) = Theme.of(
        context,
      );
      return ColoredBox(
        color: colors.surface.withValues(alpha: shown),
        child: SafeArea(
          bottom: false,
          child: Padding(
            padding: const EdgeInsets.all(6),
            child: Row(
              children: [
                back!,
                const SizedBox(width: 10),
                Expanded(
                  child: ExcludeSemantics(
                    child: Text(
                      _sheet?.name ?? shortName(widget.title.name),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: texts.titleLarge?.copyWith(
                        color: colors.onSurface.withValues(alpha: shown),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    },
    child: Material(
      color: Colors.black45,
      shape: const CircleBorder(),
      child: BackButton(
        color: Colors.white,
        onPressed: () => Navigator.of(context).pop(),
      ),
    ),
  );

  /// Télé : le texte à gauche, l'image derrière, à droite.
  Widget _wideHead(Size size) {
    final surface = Theme.of(context).colorScheme.surface;
    final backdrop = _sheet?.backdrop?.url('w1280') ?? widget.info?.backdrop;
    return Stack(
      children: [
        Positioned.fill(
          child: backdrop == null
              ? Align(
                  alignment: Alignment.centerRight,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(0, 32, 56, 16),
                    child: AspectRatio(
                      aspectRatio: 2 / 3,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: PosterImage(
                          widget.title.poster,
                          title: widget.title.name,
                        ),
                      ),
                    ),
                  ),
                )
              : FractionallySizedBox(
                  alignment: Alignment.centerRight,
                  widthFactor: 0.72,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      FadedImage(backdrop, cacheHeight: 720),
                      _shade(surface, Alignment.centerLeft, 0.55),
                      _shade(surface, Alignment.bottomCenter, 0.4),
                    ],
                  ),
                ),
        ),
        ConstrainedBox(
          constraints: BoxConstraints(minHeight: size.height * 0.62),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 28, 24, 12),
            child: Align(
              alignment: Alignment.centerLeft,
              heightFactor: 1,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: size.width * 0.52,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: _head(center: false),
                    ),
                  ),
                  // Trois boutons tiennent ainsi sur une seule ligne.
                  widget.buttons,
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  /// iPhone : la grande image en haut, qui se fond dans la page.
  Widget _tallHead(Size size) {
    final surface = Theme.of(context).colorScheme.surface;
    final sheet = _sheet;
    final height = min(size.width * 1.3, size.height * 0.62);
    final image =
        (sheet?.poster ?? sheet?.backdrop)?.url('w780') ??
        widget.title.poster ??
        widget.info?.backdrop;
    return Stack(
      children: [
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          height: height,
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (image != null) FadedImage(image, cacheHeight: 1100),
              _shade(surface, Alignment.bottomCenter, 0.6),
            ],
          ),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(20, height - 90, 20, 12),
          child: Column(children: [..._head(center: true), widget.buttons]),
        ),
      ],
    );
  }

  /// Du fond de la page, au bord [from], à rien du tout.
  static Widget _shade(Color color, Alignment from, double share) =>
      DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: from,
            end: -from,
            colors: [color, color.withValues(alpha: 0)],
            stops: [0, share],
          ),
        ),
      );

  List<Widget> _head({required bool center}) {
    final texts = Theme.of(context).textTheme;
    final sheet = _sheet;
    final info = widget.info;
    final name = Text(
      sheet?.name ?? shortName(widget.title.name),
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      textAlign: center ? TextAlign.center : null,
      style: texts.headlineMedium?.copyWith(fontWeight: FontWeight.bold),
    );
    final logo = sheet?.logo;
    final plot = sheet?.plot ?? info?.plot;
    final score = sheet?.score ?? info?.score;
    // Certains fournisseurs écrivent des minutes là où l'on attend des secondes.
    final duration =
        sheet?.duration ??
        switch (info?.duration) {
          final own? when own >= _shortest => own,
          _ => null,
        };
    final seasons = widget.seasons;
    final genres = sheet?.genres ?? const [];
    final facts = [
      ?sheet?.released?.year.toString() ?? widget.title.year,
      if (seasons > 0)
        tr(
          '$seasons saison${seasons > 1 ? 's' : ''}',
          '$seasons season${seasons > 1 ? 's' : ''}',
        )
      else if (duration != null && widget.title.kind == TitleKind.movie)
        spoken(duration),
      if (genres.isNotEmpty) genres.take(2).join(', ') else ?info?.genre,
    ];
    return [
      // Même hauteur avec ou sans logo : rien ne bouge quand il arrive.
      SizedBox(
        height: 84,
        child: Align(
          alignment: center ? Alignment.bottomCenter : Alignment.bottomLeft,
          child: logo == null
              ? name
              : Semantics(
                  label: sheet!.name,
                  child: Image.network(
                    logo.url('w500'),
                    fit: BoxFit.contain,
                    width: 300,
                    alignment: center
                        ? Alignment.bottomCenter
                        : Alignment.bottomLeft,
                    errorBuilder: (_, _, _) => name,
                  ),
                ),
        ),
      ),
      const SizedBox(height: 12),
      Wrap(
        spacing: 10,
        runSpacing: 6,
        alignment: center ? WrapAlignment.center : WrapAlignment.start,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          if (score != null)
            Row(
              mainAxisSize: MainAxisSize.min,
              spacing: 4,
              children: [
                const Icon(Icons.star, size: 18, color: Color(0xFFFFC94D)),
                Text(tr('$score %', '$score%')),
              ],
            ),
          if (sheet?.certificate case final certificate?)
            DecoratedBox(
              decoration: BoxDecoration(
                border: Border.all(
                  color: Theme.of(context).colorScheme.outline,
                ),
                borderRadius: BorderRadius.circular(4),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: Text(certificate),
              ),
            ),
          if (facts.isNotEmpty) Text(facts.join(' · ')),
        ],
      ),
      const SizedBox(height: 10),
      if (plot != null) _plot(plot),
      const SizedBox(height: 12),
    ];
  }

  /// Trois lignes; un clic montre le reste.
  Widget _plot(String plot) => LayoutBuilder(
    builder: (context, constraints) {
      const lines = 3;
      final colors = Theme.of(context).colorScheme;
      final style = Theme.of(context).textTheme.bodyLarge
          ?.copyWith(color: colors.onSurfaceVariant);
      final painter = TextPainter(
        text: TextSpan(text: plot, style: style),
        textDirection: TextDirection.ltr,
        textScaler: MediaQuery.textScalerOf(context),
        maxLines: lines,
      )..layout(maxWidth: constraints.maxWidth - 16);
      final long = painter.didExceedMaxLines;
      painter.dispose();
      Widget text(bool focused) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: focused ? colors.surfaceContainerHighest : null,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              plot,
              style: style,
              maxLines: _wholePlot ? 12 : lines,
              overflow: TextOverflow.ellipsis,
            ),
            if (long)
              Text(
                _wholePlot ? tr('Moins', 'Less') : tr('Plus', 'More'),
                style: style?.copyWith(
                  color: colors.primary,
                  fontWeight: FontWeight.bold,
                ),
              ),
          ],
        ),
      );
      return long
          ? Pressable(
              onPressed: () => setState(() => _wholePlot = !_wholePlot),
              builder: (_, focused) => text(focused),
            )
          : text(false);
    },
  );

  Widget _cast(List<CastMember> cast) => LabeledRow(
    title: tr('Distribution', 'Cast'),
    height: 158,
    child: ListView.separated(
      scrollDirection: Axis.horizontal,
      padding: rowSide,
      itemCount: cast.length,
      separatorBuilder: (_, _) => const SizedBox(width: 12),
      itemBuilder: (_, i) => _CastTile(cast[i]),
    ),
  );

  Widget _pictures(List<SheetImage> pictures) => LabeledRow(
    title: tr('Images', 'Pictures'),
    height: 135,
    child: ListView.separated(
      scrollDirection: Axis.horizontal,
      padding: rowSide,
      itemCount: pictures.length,
      separatorBuilder: (_, _) => const SizedBox(width: 14),
      itemBuilder: (_, i) => AspectRatio(
        aspectRatio: 16 / 9,
        child: Pressable(
          onPressed: () => unawaited(
            Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => PicturesScreen(pictures: pictures, first: i),
              ),
            ),
          ),
          builder: (_, focused) =>
              FocusFrame(focused, child: FadedImage(pictures[i].url('w500'))),
        ),
      ),
    ),
  );

  Widget _facts(bool wide) {
    final texts = Theme.of(context).textTheme;
    final sheet = _sheet;
    final info = widget.info;
    final movie = widget.title.kind == TitleKind.movie;
    final directors = sheet?.directors ?? const [];
    final facts = [
      if (directors.isNotEmpty)
        (
          movie ? tr('Réalisation', 'Director') : tr('Création', 'Created by'),
          directors.join(', '),
        )
      else if (info?.director case final director?)
        (tr('Réalisation', 'Director'), director),
      if (sheet == null || sheet.cast.isEmpty)
        if (info?.cast case final cast?) (tr('Distribution', 'Cast'), cast),
      if (sheet?.genres case final genres? when genres.isNotEmpty)
        ('Genre', genres.join(', ')),
      if (sheet?.released case final released?)
        (
          movie
              ? tr('Sortie', 'Released')
              : tr('Première diffusion', 'First aired'),
          longDate(released),
        ),
      if (sheet?.countries case final countries? when countries.isNotEmpty)
        (tr('Pays', 'Country'), countries.join(', ')),
      if (widget.video case final video?) (tr('Vidéo', 'Video'), video),
      if (widget.audio case final audio?) (tr('Son', 'Sound'), audio),
      (
        tr('Version de ton fournisseur', 'Your provider’s version'),
        widget.title.name,
      ),
    ];
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 14, 24, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 12,
        children: [
          Text(tr('Informations', 'Information'), style: texts.titleMedium),
          Wrap(
            spacing: 24,
            runSpacing: 14,
            children: [
              for (final (label, value) in facts)
                SizedBox(
                  width: wide ? 260 : double.infinity,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        label,
                        style: texts.bodySmall?.copyWith(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                      Text(value),
                    ],
                  ),
                ),
            ],
          ),
          if (sheet != null)
            Text('Infos et images : TMDB', style: texts.bodySmall),
        ],
      ),
    );
  }
}

/// « 13 novembre 2022 ».
String longDate(DateTime date) => tr(
  '${date.day == 1 ? '1er' : date.day} ${_months[date.month - 1]} '
      '${date.year}',
  '${_months[date.month - 1]} ${date.day}, ${date.year}',
);

List<String> get _months => [
  tr('janvier', 'January'),
  tr('février', 'February'),
  tr('mars', 'March'),
  tr('avril', 'April'),
  tr('mai', 'May'),
  tr('juin', 'June'),
  tr('juillet', 'July'), //
  tr('août', 'August'),
  tr('septembre', 'September'),
  tr('octobre', 'October'),
  tr('novembre', 'November'),
  tr('décembre', 'December'),
];

/// Gros bouton de lecture.
class PlayButton extends StatelessWidget {
  const PlayButton({
    super.key,
    required this.label,
    required this.icon,
    required this.onPressed,
    this.primary = true,
    this.autofocus = false,
  });

  final String label;
  final IconData icon;
  final VoidCallback onPressed;
  final bool primary;
  final bool autofocus;

  @override
  Widget build(BuildContext context) => Pressable(
    onPressed: onPressed,
    autofocus: autofocus,
    builder: (context, focused) {
      final ThemeData(colorScheme: colors, textTheme: texts) = Theme.of(
        context,
      );
      final (back, front) = focused
          ? (colors.onSurface, colors.surface)
          : primary
          ? (colors.primary, colors.onPrimary)
          : (colors.surfaceContainerHigh, colors.onSurface);
      return DecoratedBox(
        decoration: ShapeDecoration(color: back, shape: const StadiumBorder()),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 12, 24, 12),
          child: Row(
            mainAxisSize: touchOnly ? MainAxisSize.max : MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            spacing: 8,
            children: [
              Icon(icon, color: front),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: texts.titleMedium?.copyWith(color: front),
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}

/// Garde le titre dans « Ma liste », ou l'en retire.
class MyListButton extends StatefulWidget {
  const MyListButton({super.key, required this.title, required this.list});

  final VodTitle title;
  final MyList list;

  @override
  State<MyListButton> createState() => _MyListButtonState();
}

class _MyListButtonState extends State<MyListButton> {
  late final _saved = widget.list.contains(widget.title);

  @override
  Widget build(BuildContext context) => StreamBuilder(
    stream: _saved,
    builder: (_, snapshot) => PlayButton(
      label: tr('Ma liste', 'My List'),
      icon: snapshot.data ?? false ? Icons.check : Icons.add,
      primary: false,
      onPressed: () => unawaited(widget.list.toggle(widget.title)),
    ),
  );
}

/// Coins ronds, et un cadre quand la manette est dessus.
class FocusFrame extends StatelessWidget {
  const FocusFrame(this.focused, {super.key, required this.child});

  final bool focused;
  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
    foregroundDecoration: BoxDecoration(
      border: focused
          ? Border.all(color: Theme.of(context).colorScheme.onSurface, width: 4)
          : null,
      borderRadius: BorderRadius.circular(10),
    ),
    clipBehavior: Clip.antiAlias,
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.surfaceContainerHigh,
      borderRadius: BorderRadius.circular(10),
    ),
    child: child,
  );
}

class _CastTile extends StatelessWidget {
  const _CastTile(this.member);

  final CastMember member;

  @override
  Widget build(BuildContext context) {
    final ThemeData(colorScheme: colors, textTheme: texts) = Theme.of(context);
    // À la manette, il faut s'y arrêter pour voir la suite de la rangée.
    return Focus(
      canRequestFocus: !touchOnly,
      child: Builder(
        builder: (context) => SizedBox(
          width: 100,
          child: Column(
            children: [
              Container(
                width: 88,
                height: 88,
                clipBehavior: Clip.antiAlias,
                foregroundDecoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Focus.of(context).hasFocus
                      ? Border.all(color: colors.onSurface, width: 4)
                      : null,
                ),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: colors.surfaceContainerHigh,
                ),
                child: switch (member.photo) {
                  final photo? => FadedImage(
                    photo.url('w185'),
                    cacheHeight: 264,
                  ),
                  null => Icon(Icons.person, color: colors.onSurfaceVariant),
                },
              ),
              const SizedBox(height: 6),
              Text(
                member.name,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: texts.bodyMedium,
              ),
              if (member.role case final role?)
                Text(
                  role,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: texts.bodySmall?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Image qui apparaît en douceur, et rien si elle manque.
class FadedImage extends StatelessWidget {
  const FadedImage(this.url, {super.key, this.cacheHeight = 300});

  final String url;

  /// Les images d'origine sont énormes, et la mémoire va à la réserve.
  final int cacheHeight;

  @override
  Widget build(BuildContext context) => Image.network(
    url,
    fit: BoxFit.cover,
    alignment: Alignment.topCenter,
    cacheHeight: cacheHeight,
    frameBuilder: (_, child, frame, already) => already
        ? child
        : AnimatedOpacity(
            opacity: frame == null ? 0 : 1,
            duration: const Duration(milliseconds: 250),
            child: child,
          ),
    errorBuilder: (_, _, _) => const SizedBox.shrink(),
  );
}
