import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vgai_mobile/features/cameras/live_view.dart';

void main() {
  test('live view is on for every camera until turned off, and toggles per camera', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final off = container.read(liveViewOffProvider.notifier);

    expect(container.read(liveViewOffProvider), isEmpty);
    off.toggle('cam1');
    expect(container.read(liveViewOffProvider), {'cam1'});
    off.toggle('cam2');
    off.toggle('cam1');
    expect(container.read(liveViewOffProvider), {'cam2'});
  });
}
