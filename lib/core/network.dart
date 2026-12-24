import 'dart:async';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:http/io_client.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// How long a Supabase call (sign-in, account check, session refresh) waits
/// for an answer. Without a limit, a phone on Wi-Fi with no internet behind
/// it waits minutes for the connection to give up, and the screen spins.
const supabaseTimeLimit = Duration(seconds: 15);

/// Sign-in, registration, password reset or the account check couldn't reach
/// Supabase, which is on the internet, not on the VisionGuard server.
const signInUnreachableMessage =
    "Can't reach VisionGuard's sign-in service. Check that the phone is connected to the internet, "
    'then try again.';

/// Any other request that couldn't connect.
const noConnectionMessage = "Can't connect. Check that the phone is connected to the internet, then try again.";

/// HTTP client for Supabase that gives up after [limit] instead of waiting
/// for the phone's own connection timeout, which can be two minutes or more.
class TimeLimitedClient extends http.BaseClient {
  TimeLimitedClient({http.Client? inner, this.limit = supabaseTimeLimit})
    : _inner = inner ?? IOClient(HttpClient()..connectionTimeout = const Duration(seconds: 10));

  final http.Client _inner;
  final Duration limit;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    final response = _inner.send(request);
    return response.timeout(
      limit,
      onTimeout: () {
        // If an answer still turns up, read and drop it to free the connection.
        response.then((r) => r.stream.drain<void>(), onError: (Object _) {}).ignore();
        throw TimeoutException('No answer within ${limit.inSeconds} s', limit);
      },
    );
  }

  @override
  void close() => _inner.close();
}

/// True when [error] means the server couldn't be reached at all (no internet,
/// or no answer in time), as opposed to the server turning the request down.
bool isNetworkError(Object error) =>
    error is SocketException ||
    error is TimeoutException ||
    error is TlsException ||
    error is http.ClientException ||
    // Supabase sign-in wraps every failed connection (and server outages) in this.
    error is AuthRetryableFetchException;
