import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:vgai_mobile/core/api_client.dart';
import 'package:vgai_mobile/core/auth_controller.dart';
import 'package:vgai_mobile/core/network.dart';

/// A server that never answers: Supabase as seen from Wi-Fi with no internet.
class _SilentServer extends http.BaseClient {
  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) => Completer<http.StreamedResponse>().future;
}

void main() {
  const limit = Duration(milliseconds: 50);
  TimeLimitedClient silent() => TimeLimitedClient(inner: _SilentServer(), limit: limit);

  test('a request with no answer gives up at the time limit', () async {
    final watch = Stopwatch()..start();
    await expectLater(silent().get(Uri.parse('https://example.test/')), throwsA(isA<TimeoutException>()));
    expect(watch.elapsed, lessThan(const Duration(seconds: 2)));
  });

  test('answers within the limit come through unchanged', () async {
    final client = TimeLimitedClient(inner: MockClient((_) async => http.Response('ok', 200)), limit: limit);
    final r = await client.get(Uri.parse('https://example.test/'));
    expect((r.statusCode, r.body), (200, 'ok'));
  });

  test('sign-in with no answer stops quickly and reads plainly', () async {
    final auth = GoTrueClient(url: 'https://example.test/auth/v1', autoRefreshToken: false, httpClient: silent());
    addTearDown(auth.dispose);
    Object? error;
    try {
      await auth.signInWithPassword(email: 'someone@example.test', password: 'not-a-real-password');
    } catch (e) {
      error = e;
    }
    expect(error, isA<AuthRetryableFetchException>());
    expect(isNetworkError(error!), isTrue);
    expect(describeError(error), signInUnreachableMessage);
  });

  test('the account check with no answer stops quickly and counts as offline', () async {
    final rest = PostgrestClient('https://example.test/rest/v1', httpClient: silent());
    addTearDown(rest.dispose);
    Object? error;
    try {
      await rest.from('profiles').select('id').eq('id', 'x').maybeSingle().retry(enabled: false);
    } catch (e) {
      error = e;
    }
    expect(error, isA<TimeoutException>());
    expect(isNetworkError(error!), isTrue);
  });

  test('failed connections count as offline; refusals do not', () {
    for (final e in <Object>[
      const SocketException('Failed host lookup'),
      TimeoutException('no answer'),
      http.ClientException('Connection closed'),
      const HandshakeException('bad certificate'),
      AuthRetryableFetchException(),
    ]) {
      expect(isNetworkError(e), isTrue, reason: '$e');
    }
    for (final e in <Object>[
      const AuthApiException('Invalid login credentials', statusCode: '400', code: 'invalid_credentials'),
      PostgrestException(message: 'permission denied'),
      const FormatException('bad json'),
    ]) {
      expect(isNetworkError(e), isFalse, reason: '$e');
    }
  });

  test('offline errors never show the raw exception or the Supabase address', () {
    final raw = AuthRetryableFetchException(
      message: "ClientException with SocketException: Failed host lookup: 'abc.supabase.co'",
    );
    expect(describeError(raw), signInUnreachableMessage);
    expect(describeError(raw), isNot(contains('supabase.co')));
    expect(describeError(const SocketException('Failed host lookup')), noConnectionMessage);
    expect(describeError(const AuthApiException('Invalid login credentials')), 'Invalid login credentials');
  });

  test('offline account checks back off to every 30 seconds', () {
    expect([for (var i = 0; i < 6; i++) profileRetryDelay(i).inSeconds], [5, 10, 20, 30, 30, 30]);
  });
}
