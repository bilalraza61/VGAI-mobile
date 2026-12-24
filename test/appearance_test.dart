import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vgai_mobile/core/appearance.dart';
import 'package:vgai_mobile/core/providers.dart';
import 'package:vgai_mobile/core/ui.dart';

void main() {
  tearDown(() => VG.usePalette(VGPalette.dark));

  test('Auto follows the phone; Dark and Light ignore it', () {
    for (final phone in Brightness.values) {
      expect(Appearance.dark.paletteFor(phone), same(VGPalette.dark));
      expect(Appearance.light.paletteFor(phone), same(VGPalette.light));
    }
    expect(Appearance.auto.paletteFor(Brightness.light), same(VGPalette.light));
    expect(Appearance.auto.paletteFor(Brightness.dark), same(VGPalette.dark));
  });

  Future<ProviderContainer> appWith(Map<String, Object> saved) async {
    SharedPreferences.setMockInitialValues(saved);
    final prefs = await SharedPreferences.getInstance();
    final container = ProviderContainer(overrides: [prefsProvider.overrideWithValue(prefs)]);
    addTearDown(container.dispose);
    return container;
  }

  test('dark is the default, and the choice is remembered', () async {
    final fresh = await appWith({});
    expect(fresh.read(appearanceProvider), Appearance.dark);

    await fresh.read(appearanceProvider.notifier).set(Appearance.auto);
    expect(fresh.read(appearanceProvider), Appearance.auto);
    expect(fresh.read(prefsProvider).getString('appearance'), 'auto');

    expect((await appWith({'appearance': 'light'})).read(appearanceProvider), Appearance.light);
    expect((await appWith({'appearance': 'sepia'})).read(appearanceProvider), Appearance.dark);
  });

  test('the light palette drives VG and the theme; camera frames stay dark', () {
    expect(VG.isLight, isFalse);
    expect(buildTheme().colorScheme.brightness, Brightness.dark);

    VG.usePalette(VGPalette.light);
    expect(VG.isLight, isTrue);
    expect(VG.background, VGPalette.light.background);
    final theme = buildTheme();
    expect(theme.colorScheme.brightness, Brightness.light);
    expect(theme.scaffoldBackgroundColor, VGPalette.light.background);
    expect(VG.monitor, same(VGPalette.dark));
  });

  testWidgets('switching repaints every widget and keeps what was typed', (tester) async {
    final painter = _CountingPainter();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              const _Swatch(),
              RepaintBoundary(
                child: CustomPaint(painter: painter, size: const Size(20, 20)),
              ),
              const TextField(),
            ],
          ),
        ),
      ),
    );
    await tester.enterText(find.byType(TextField), 'kept');
    await tester.pump();
    final field = tester.state(find.byType(EditableText));
    final paintsBefore = painter.paints;
    Color swatch() => tester.widget<ColoredBox>(find.byKey(_Swatch.box)).color;
    expect(swatch(), VGPalette.dark.card);

    VG.usePalette(VGPalette.light);
    refreshForPalette(tester.element(find.byType(MaterialApp)));
    await tester.pump();

    // A const widget picks up the new colour, a painter that never asks to
    // repaint is painted again, and the text field is the same one.
    expect(swatch(), VGPalette.light.card);
    expect(painter.paints, greaterThan(paintsBefore));
    expect(find.text('kept'), findsOneWidget);
    expect(tester.state(find.byType(EditableText)), same(field));
  });
}

class _Swatch extends StatelessWidget {
  const _Swatch();
  static const box = Key('swatch');

  @override
  Widget build(BuildContext context) =>
      ColoredBox(key: box, color: VG.card, child: const SizedBox(width: 20, height: 20));
}

/// Reads its colour while painting, like the chart painters do.
class _CountingPainter extends CustomPainter {
  int paints = 0;

  @override
  void paint(Canvas canvas, Size size) {
    paints++;
    canvas.drawRect(Offset.zero & size, Paint()..color = VG.primary);
  }

  @override
  bool shouldRepaint(_CountingPainter oldDelegate) => false;
}
