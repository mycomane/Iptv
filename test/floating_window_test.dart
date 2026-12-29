import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:iptv/playback/floating_window.dart';
import 'package:iptv/ui/touch.dart';

void main() {
  const channel = MethodChannel('trivue/pip');
  final calls = <String>[];
  var held = false;

  void answer(WidgetTester tester) {
    calls.clear();
    held = false;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (
      call,
    ) async {
      calls.add(call.method);
      return switch (call.method) {
        'enable' => true,
        'holds' => held,
        _ => null,
      };
    });
  }

  Future<void> tell(WidgetTester tester, String method, [Object? value]) =>
      tester.binding.defaultBinaryMessenger.handlePlatformMessage(
        channel.name,
        channel.codec.encodeMethodCall(MethodCall(method, value)),
        (_) {},
      );

  testWidgets('petite fenêtre : gestes, fermeture, et relais d’un écran à '
      'l’autre', (tester) async {
    answer(tester);
    final seen = <String>[];
    FloatingWindow open(String name) => FloatingWindow(
      live: false,
      onPlaying: (playing) => seen.add('$name $playing'),
      onSkip: (step) => seen.add('$name ${step.inSeconds}'),
      onClosed: () => seen.add('$name fermée'),
    );
    final first = open('a');
    await tester.pump();
    expect(first.available, isTrue);
    await tell(tester, 'open');
    expect(first.open, isTrue);
    await tell(tester, 'playing', false);
    await tell(tester, 'skip', -15.0);
    // Fermée dans l'appli : on continue ici. Ailleurs : on arrête.
    await tell(tester, 'closed', false);
    expect(first.open, isFalse);
    expect(seen, ['a false', 'a -15']);
    await tell(tester, 'closed', true);
    expect(seen.last, 'a fermée');

    // L'ancien écran se ferme après l'ouverture du nouveau.
    final second = open('b');
    await tester.pump();
    first.dispose();
    expect(calls, isNot(contains('disable')));
    await tell(tester, 'playing', true);
    expect(seen.last, 'b true');
    second.dispose();
    expect(calls.last, 'disable');
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets('petite fenêtre : attend un instant avant d’abandonner', (
    tester,
  ) async {
    answer(tester);
    final window = FloatingWindow(
      live: true,
      onPlaying: (_) {},
      onSkip: (_) {},
      onClosed: () {},
    );
    await tester.pump();
    bool? kept;
    window.holds().then((value) => kept = value);
    await tester.pump(const Duration(milliseconds: 300));
    expect(kept, isNull);
    held = true;
    await tester.pump(const Duration(milliseconds: 300));
    expect(kept, isTrue);
    held = false;
    window.holds().then((value) => kept = value);
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    expect(kept, isFalse);
    window.dispose();
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets('petite fenêtre : Android rapetisse l’appli', (tester) async {
    answer(tester);
    held = true;
    androidTouch = true;
    addTearDown(() => androidTouch = false);
    final window = FloatingWindow(
      live: true,
      onPlaying: (_) {},
      onSkip: (_) {},
      onClosed: () {},
    );
    await tester.pump();
    expect(window.available, isTrue);
    expect(window.shrunk, isFalse);
    await tell(tester, 'open');
    expect(window.shrunk, isTrue);
    // Arrêtée par Android : fermée ou écran verrouillé, on libère le flux.
    expect(await window.holds(), isFalse);
    window
      ..shape('')
      ..shape('1280 × 720')
      ..shape('1280 × 720');
    expect(calls, ['enable', 'shape']);
    window.dispose();
  });

  testWidgets('petite fenêtre : rien sur la télé', (tester) async {
    answer(tester);
    final window = FloatingWindow(
      live: true,
      onPlaying: (_) {},
      onSkip: (_) {},
      onClosed: () {},
    );
    expect(await window.holds(), isFalse);
    window.dispose();
    expect(calls, isEmpty);
  });
}
