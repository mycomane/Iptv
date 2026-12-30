"""Temporaire : visite courte de l'envoi à la télé, qui dit tout au journal."""
import re, subprocess, sys

swift = 'third_party/media_kit_video/ios/Classes/plugin/Casting.swift'
if sys.argv[1].startswith('ancien'):
    open(swift, 'w').write(
        subprocess.check_output(['git', 'show', '0a306bb:' + swift], text=True))
s = open(swift).read()

def r(a, b):
    global s
    assert s.count(a) == 1, (a, s.count(a))
    s = s.replace(a, b)

r('    let item = AVPlayerItem(url: url)\n',
  '    NSLog("ENVOI load")\n    let item = AVPlayerItem(url: url)\n')
r('  private func tell(_ state: String) {\n',
  '  private func tell(_ state: String) {\n    NSLog("ENVOI etat \\(state)")\n')
r('    openSession()\n    silence = try?',
  '    NSLog("ENVOI avant session")\n    openSession()\n    NSLog("ENVOI apres session")\n    silence = try?')
open(swift, 'w').write(s)

demo = 'tool/iphone_demo.dart'
s = open(demo).read()
r("""  ('tele2-attente', 'Revenir sur l’iPhone'),\n""", "  ('tele2-attente', ''),\n];\nconst _rest = [\n")
r("  _request.writeAsStringSync('fin');", """  _rest.length;
  final text = _find((w) => w is Text && (w.data ?? '').contains('liste lue'));
  debugPrint('ENVOI ecran ${(text?.widget as Text?)?.data?.replaceAll('\\n', ' ')}');
  _request.writeAsStringSync('fin');""")
open(demo, 'w').write(s)
