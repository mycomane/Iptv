"""Temporaire : enlève un morceau de l'ouverture pour trouver lequel éteint
le téléphone Android simulé."""
import re, sys
v = sys.argv[1]
f = 'lib/ui/opening.dart'
s = open(f).read()

def r(a, b, n=1):
    global s
    assert s.count(a) >= 1, a
    s = s.replace(a, b)

# Dit où en est l'animation, pour voir la dernière image avant la panne.
r('builder: (context, _) => _Scene(', "builder: (context, _) { debugPrint('OUVERTURE ${(_time.value * 5.6).toStringAsFixed(2)}'); return _Scene(")
i = s.index('return _Scene(')
j = i + len('return _Scene(')
depth = 1
while depth:
    depth += {'(': 1, ')': -1}.get(s[j], 0)
    j += 1
s = s[:j] + '; }' + s[j:]
if v == 'sans-degrades':
    a = s.index('  void _play('); b = s.index('  /// Le « pouf »')
    s = s[:a] + '''  void _play(Canvas canvas, Offset at, double scale, int i) {
    canvas
      ..save()
      ..translate(at.dx, at.dy)
      ..scale(scale)
      ..drawPath(_shape, Paint()..color = _colors[i].first)
      ..restore();
  }

''' + s[b:]
elif v == 'sans-pouf':
    r('if (after > 0) _burst(canvas, center, after);', '')
elif v == 'sans-traits':
    r('for (final width in const [64.0, 44.0, 26.0, 10.0])', 'for (final width in const <double>[])')
    s = re.sub(r'\n      \.\.drawPath\(\n        _shape,\n        Paint\(\)\n          \.\.style = PaintingStyle\.stroke.*?\n      \)(?=\n      \.\.restore)', '', s, flags=re.S)
elif v == 'sans-textes':
    r('for (final (i, section) in _order.indexed)\n          Positioned(', 'for (final (i, section) in <(int, Section)>[])\n          Positioned(')
open(f, 'w').write(s)
if v == 'sans-impeller':
    m = 'android/app/src/main/AndroidManifest.xml'
    t = open(m).read()
    t = t.replace('</application>', '<meta-data android:name="io.flutter.embedding.android.EnableImpeller" android:value="false" /></application>', 1)
    open(m, 'w').write(t)
