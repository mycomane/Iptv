import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:iptv/playback/screen_rate.dart';

void main() {
  const film = 24000 / 1001;
  List<ScreenMode> modes(List<double> rates) => [
    for (final (i, rate) in rates.indexed) (id: i + 1, rate: rate),
  ];

  test('choisit le rythme du film', () {
    double? pick(double fps, List<double> rates) =>
        ScreenRate.best(fps, 1, modes(rates))?.rate;
    expect(pick(film, [60, 24, 50, 23.976025]), 23.976025);
    expect(pick(24, [60, 24, 50, 23.976025]), 24);
    expect(pick(film, [60, 24, 50]), 24);
    // Chaque image cinq fois : aussi régulier, et plus souple.
    expect(pick(24, [60, 24, 120]), 120);
    expect(pick(25, [60, 24, 50]), 50);
    // Rien de mieux, ou déjà bien.
    expect(pick(film, [60]), isNull);
    expect(pick(30, [60, 30]), isNull);
    expect(pick(0, [60, 24]), isNull);
  });

  testWidgets('demande une fois, puis rend l’écran', (tester) async {
    const channel = MethodChannel('iptv/device');
    final asked = <Object?>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (
      call,
    ) async {
      if (call.method == 'screenMode') asked.add(call.arguments);
      return call.method == 'screen'
          ? {
              'current': 1,
              'modes': [
                {'id': 1, 'rate': 60.0},
                {'id': 2, 'rate': 23.976},
              ],
            }
          : null;
    });
    final screen = ScreenRate();
    await screen.match(0);
    await screen.match(film);
    await screen.match(film);
    expect(asked, [2]);
    expect(screen.summary, '24 Hz (24, 60)');
    await screen.release();
    await screen.release();
    expect(asked, [2, 0]);
  });
}
