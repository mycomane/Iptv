import '../lang.dart';

import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'section.dart';

/// L'ouverture : le logo du système s'ouvre en trois (chaînes, séries, films),
/// puis les trois se rejoignent. L'appli se prépare dessous pendant ce temps.
///
/// Toucher l'écran, ou n'importe quelle touche de la manette, la termine.
class Opening extends StatefulWidget {
  const Opening({super.key, required this.onDone});

  final VoidCallback onDone;

  static const duration = Duration(milliseconds: 5600);

  /// Moment où les trois se touchent, en secondes.
  static const impact = 3.75;

  @override
  State<Opening> createState() => _OpeningState();
}

class _OpeningState extends State<Opening> with SingleTickerProviderStateMixin {
  static const _fade = Duration(milliseconds: 350);

  late final _time = AnimationController(
    vsync: this,
    duration: Opening.duration,
  );
  bool _leaving = false;
  late final _art = _Art(MediaQuery.devicePixelRatioOf(context));

  @override
  void initState() {
    super.initState();
    FocusManager.instance.addEarlyKeyEventHandler(_onKey);
    _time.forward().then((_) => _leave());
  }

  @override
  void dispose() {
    FocusManager.instance.removeEarlyKeyEventHandler(_onKey);
    _time.dispose();
    _art.dispose();
    super.dispose();
  }

  void _leave() {
    if (mounted && !_leaving) setState(() => _leaving = true);
  }

  /// La touche ne doit pas agir aussi sur l'accueil, caché dessous.
  KeyEventResult _onKey(KeyEvent event) {
    if (_leaving) return KeyEventResult.ignored;
    if (event is KeyDownEvent) _leave();
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    // Réglage « Réduire les animations » : le logo reste simplement assemblé.
    final still = MediaQuery.disableAnimationsOf(context);
    return IgnorePointer(
      ignoring: _leaving,
      child: AnimatedOpacity(
        opacity: _leaving ? 0 : 1,
        duration: _fade,
        onEnd: widget.onDone,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: _leave,
          child: Material(
            color: Theme.of(context).colorScheme.surface,
            child: ExcludeSemantics(
              child: LayoutBuilder(
                builder: (context, box) => AnimatedBuilder(
                  animation: _time,
                  builder: (context, _) => _Scene(
                    art: _art,
                    size: box.biggest,
                    time: still
                        ? Opening.duration.inMilliseconds / 1000
                        : _time.value * Opening.duration.inMilliseconds / 1000,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Part d'une étape déjà faite, de 0 à 1.
double _step(
  double time,
  double from,
  double to, [
  Curve curve = Curves.ease,
]) => curve.transform(((time - from) / (to - from)).clamp(0.0, 1.0));

class _Scene extends StatelessWidget {
  const _Scene({required this.art, required this.size, required this.time});

  final _Art art;
  final Size size;
  final double time;

  static const _order = [Section.live, Section.series, Section.movies];

  /// Chacun son tour, les trois pictogrammes s'allument.
  static double _lit(int i, double time) {
    final start = 1.25 + i * 0.6;
    return _step(time, start, start + 0.2) -
        _step(time, start + 0.45, start + 0.7);
  }

  @override
  Widget build(BuildContext context) {
    final center = size.center(Offset.zero);
    final height = min(size.width * 0.24, size.height * 0.3);
    final gap = min(size.width * 0.31, height * 1.6);
    final raised = height * 0.3;
    final leaving = _step(time, 3.0, 3.25);
    final name = _step(time, Opening.impact + 0.3, Opening.impact + 0.8);
    final logo = min(size.shortestSide * 0.55, 260.0);
    return Stack(
      children: [
        Positioned.fill(
          child: CustomPaint(
            painter: _Plays(
              art: art,
              time: time,
              height: height,
              gap: gap,
              raised: raised,
              logo: logo,
            ),
          ),
        ),
        for (final (i, section) in _order.indexed)
          Positioned(
            left: center.dx + (i - 1) * gap - gap / 2,
            width: gap,
            top: center.dy - raised + height * 0.72,
            child: Opacity(
              opacity:
                  _step(time, 0.75 + i * 0.12, 1.1 + i * 0.12) * (1 - leaving),
              child: Transform.scale(
                scale: 1 + 0.14 * _lit(i, time),
                child: Column(
                  spacing: height * 0.06,
                  children: [
                    Icon(
                      section.icon,
                      size: height * 0.36,
                      color: Color.lerp(
                        section.color,
                        Colors.white,
                        0.35 * _lit(i, time),
                      ),
                    ),
                    Text(
                      switch (section) {
                        Section.live => tr('Chaînes', 'Channels'),
                        Section.series => tr('Séries', 'Series'),
                        Section.movies => tr('Films', 'Movies'),
                      },
                      maxLines: 1,
                      textScaler: TextScaler.noScaling,
                      style: TextStyle(
                        fontSize: height * 0.17,
                        color: Colors.white,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        Positioned(
          left: 0,
          right: 0,
          top: center.dy + logo * 0.44 + 14 * (1 - name),
          child: Opacity(
            opacity: name,
            child: Text(
              'Trivue',
              textAlign: TextAlign.center,
              textScaler: TextScaler.noScaling,
              style: TextStyle(
                fontSize: logo * 0.2,
                letterSpacing: logo * 0.012,
                color: Colors.white,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Le dessin de `tool/ouverture.svg`, en trois morceaux qui bougent.
class _Plays extends CustomPainter {
  _Plays({
    required this.art,
    required this.time,
    required this.height,
    required this.gap,
    required this.raised,
    required this.logo,
  });

  final _Art art;
  final double time;
  final double height;
  final double gap;
  final double raised;

  /// Largeur du logo à la fin.
  final double logo;

  /// Largeur du logo que montre le système, que l'ouverture reprend.
  static const _system = 160.0;

  /// Dans le logo, sur une largeur de 800 : place et taille de chacun.
  static const _places = [(-207.3, 0.93), (-97.5, 1.0416), (32.7, 1.1718)];

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final after = time - Opening.impact;
    if (after > 0) _burst(canvas, center, after);

    // Un rebond au contact.
    final bounce = after <= 0
        ? 1.0
        : 1 + 0.22 * exp(-5 * after) * cos(after * 15);
    final width =
        (_system + (logo - _system) * _step(time, 3.0, Opening.impact)) *
        bounce;
    for (final (i, (x, scale)) in _places.indexed) {
      final apart =
          _step(time, 0.4 + i * 0.08, 1.05 + i * 0.08, Curves.easeOutBack) -
          _step(time, 3.1, Opening.impact, Curves.easeInBack);
      final lit = _Scene._lit(i, time);
      final wide = height / 520;
      final together = Offset(x, 0) * (width / 800);
      final alone = Offset((i - 1) * gap - 60 * wide, -raised);
      final s =
          (scale * width / 800) * (1 - apart) + wide * apart + wide * 0.1 * lit;
      _play(canvas, center + Offset.lerp(together, alone, apart)!, s, i);
    }
  }

  void _play(Canvas canvas, Offset at, double scale, int i) {
    _draw(canvas, art.plays[i], at, _Art.frame, scale, 1);
  }

  static void _draw(
    Canvas canvas,
    ui.Image image,
    Offset at,
    Rect frame,
    double scale,
    double opacity,
  ) => canvas.drawImageRect(
    image,
    Offset.zero & Size(image.width.toDouble(), image.height.toDouble()),
    Rect.fromLTRB(
      at.dx + frame.left * scale,
      at.dy + frame.top * scale,
      at.dx + frame.right * scale,
      at.dy + frame.bottom * scale,
    ),
    Paint()
      ..filterQuality = FilterQuality.medium
      ..color = Color.fromRGBO(255, 255, 255, opacity),
  );

  /// Le « pouf » : une lueur, un anneau et des étincelles aux trois couleurs.
  void _burst(Canvas canvas, Offset center, double after) {
    final glow = exp(-2.2 * after);
    _draw(canvas, art.glow, center, _Art.halo, logo * 1.1, 0.12 + 0.5 * glow);
    final spread = (after / 0.9).clamp(0.0, 1.0);
    if (spread == 1) return;
    final out = Curves.easeOutCubic.transform(spread);
    canvas.drawCircle(
      center,
      logo * (0.3 + 0.75 * out),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = logo * 0.025 * (1 - spread)
        ..color = Colors.white.withValues(alpha: 0.55 * (1 - spread)),
    );
    final random = Random(7);
    for (var i = 0; i < 30; i++) {
      final angle = (i + random.nextDouble()) * 2 * pi / 30;
      final far = logo * (0.35 + (0.35 + 0.65 * random.nextDouble()) * out);
      canvas.drawCircle(
        center + Offset.fromDirection(angle, far),
        logo * 0.016 * (0.5 + random.nextDouble()) * (1 - spread),
        Paint()..color = _Scene._order[i % 3].color,
      );
    }
  }

  @override
  bool shouldRepaint(_Plays old) => old.time != time || old.height != height;
}

/// Les dégradés, dessinés une seule fois. Les refaire à chaque image épuise les
/// petites puces, et éteint même le téléphone simulé d'Android.
class _Art {
  _Art(double pixelRatio) {
    // Au plus gros, au moment du rebond.
    final scale = min(0.47 * pixelRatio, 1.5);
    plays = [
      for (final colors in _colors)
        _paint(frame, scale, (canvas) => _play(canvas, colors)),
    ];
    glow = _paint(
      halo,
      128,
      (canvas) => canvas.drawCircle(
        Offset.zero,
        1,
        Paint()
          ..shader = const RadialGradient(
            colors: [Color(0xFFFF6E96), Color(0x00B07CFF)],
          ).createShader(halo),
      ),
    );
  }

  late final List<ui.Image> plays;
  late final ui.Image glow;

  /// La forme, avec la place de son ombre.
  static final frame = _bounds.inflate(90);
  static const halo = Rect.fromLTRB(-1, -1, 1, 1);

  static final _shape = Path()
    ..moveTo(-150, -205)
    ..quadraticBezierTo(-150, -285, -80, -248)
    ..lineTo(238, -52)
    ..quadraticBezierTo(300, 0, 238, 52)
    ..lineTo(-80, 248)
    ..quadraticBezierTo(-150, 285, -150, 205)
    ..close();
  static const _bounds = Rect.fromLTRB(-150, -260, 269, 260);

  static const _colors = [
    [Color(0xF24FE3FF), Color(0xF22F6BFF)],
    [Color(0xEDC77DFF), Color(0xED7A35FF)],
    [Color(0xFFFFC27A), Color(0xFFFF7A6B), Color(0xFFFF3F86)],
  ];
  static const _rim = [Color(0xF2FFFFFF), Color(0x1AFFFFFF), Color(0x59FFFFFF)];

  static ui.Image _paint(Rect frame, double scale, void Function(Canvas) draw) {
    final recorder = ui.PictureRecorder();
    draw(
      Canvas(recorder)
        ..scale(scale)
        ..translate(-frame.left, -frame.top),
    );
    final picture = recorder.endRecording();
    final image = picture.toImageSync(
      (frame.width * scale).ceil(),
      (frame.height * scale).ceil(),
    );
    picture.dispose();
    return image;
  }

  static void _play(Canvas canvas, List<Color> colors) {
    canvas
      ..drawPath(
        _shape.shift(const Offset(0, 22)),
        Paint()
          ..color = const Color(0x8005020F)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 26),
      )
      ..drawPath(
        _shape,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: colors,
          ).createShader(_bounds),
      )
      ..drawPath(
        _shape,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 9
          ..shader = const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: _rim,
            stops: [0, 0.45, 1],
          ).createShader(_bounds),
      );
  }

  void dispose() {
    for (final image in [...plays, glow]) {
      image.dispose();
    }
  }
}
