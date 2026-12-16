import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vgai_mobile/core/api_client.dart';
import 'package:vgai_mobile/core/providers.dart';
import 'package:vgai_mobile/core/ui.dart';
import 'package:vgai_mobile/widgets/connection_banner.dart';

void main() {
  final req = RequestOptions(path: '/events');

  test('connection failures are told apart from server answers', () {
    expect(isConnectionError(DioException(requestOptions: req, type: DioExceptionType.connectionError)), isTrue);
    expect(isConnectionError(DioException(requestOptions: req, type: DioExceptionType.connectionTimeout)), isTrue);
    expect(
      isConnectionError(
        DioException(
          requestOptions: req,
          type: DioExceptionType.badResponse,
          response: Response(requestOptions: req, statusCode: 403),
        ),
      ),
      isFalse,
    );
    expect(isConnectionError(Exception('x')), isFalse);
  });

  testWidgets('offline screen explains the problem and offers next steps', (tester) async {
    SharedPreferences.setMockInitialValues({'server_url': 'http://192.168.0.101:8000'});
    final prefs = await SharedPreferences.getInstance();
    var retried = 0;
    await tester.binding.setSurfaceSize(const Size(360, 780));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      ProviderScope(
        overrides: [prefsProvider.overrideWithValue(prefs)],
        child: MaterialApp(
          theme: buildTheme(Brightness.dark),
          home: Scaffold(body: OfflineView(onRetry: () => retried++)),
        ),
      ),
    );

    expect(find.text("Can't reach VisionGuard"), findsOneWidget);
    expect(find.text('http://192.168.0.101:8000'), findsOneWidget);
    expect(find.text('Server settings'), findsOneWidget);
    await tester.tap(find.text('Try again'));
    expect(retried, 1);
    expect(tester.takeException(), isNull);
  });
}
