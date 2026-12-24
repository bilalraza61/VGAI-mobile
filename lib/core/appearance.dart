import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'providers.dart';
import 'ui.dart';

/// The app's look, chosen in Settings. Dark ("Night watch") is the default.
enum Appearance {
  dark('Dark', Icons.dark_mode_outlined),
  light('Light', Icons.light_mode_outlined),
  auto('Auto', Icons.brightness_auto_outlined);

  const Appearance(this.label, this.icon);
  final String label;
  final IconData icon;

  /// The palette to use while the phone itself is set to [phone].
  VGPalette paletteFor(Brightness phone) => switch (this) {
    Appearance.dark => VGPalette.dark,
    Appearance.light => VGPalette.light,
    Appearance.auto => phone == Brightness.light ? VGPalette.light : VGPalette.dark,
  };
}

const _appearanceKey = 'appearance';

class AppearanceNotifier extends Notifier<Appearance> {
  @override
  Appearance build() {
    final saved = ref.watch(prefsProvider).getString(_appearanceKey);
    return Appearance.values.firstWhere((a) => a.name == saved, orElse: () => Appearance.dark);
  }

  Future<void> set(Appearance appearance) async {
    state = appearance;
    await ref.read(prefsProvider).setString(_appearanceKey, appearance.name);
  }
}

final appearanceProvider = NotifierProvider<AppearanceNotifier, Appearance>(AppearanceNotifier.new);

/// Rebuilds and repaints everything below [root] after [VG.usePalette].
/// Screens read [VG] colours directly, so each widget has to run again; open
/// screens, scroll positions and typed text stay as they are.
void refreshForPalette(Element root) {
  void refresh(Element element) {
    element.markNeedsBuild();
    if (element is RenderObjectElement) element.renderObject.markNeedsPaint();
    element.visitChildren(refresh);
  }

  root.visitChildren(refresh);
}
