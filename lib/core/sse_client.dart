import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import 'server_address.dart';

/// Connects to a server-sent events endpoint and yields each `data:` payload
/// decoded as JSON. Reconnects with backoff until the subscription is cancelled.
/// [token] is called on every (re)connect so refreshed sessions are picked up.
Stream<Map<String, dynamic>> sseJsonStream(Uri uri, {String? Function()? token}) async* {
  // Never send the sign-in token over plain HTTP in a release build.
  if (!isAllowedServerUrl(uri.toString())) {
    yield {'__connection_error': httpsRequiredMessage};
    return;
  }
  var retryDelay = const Duration(seconds: 2);
  while (true) {
    final client = http.Client();
    try {
      final request = http.Request('GET', uri)
        ..headers['Accept'] = 'text/event-stream'
        ..headers['Cache-Control'] = 'no-cache';
      final t = token?.call();
      if (t != null) request.headers['Authorization'] = 'Bearer $t';
      final response = await client.send(request).timeout(const Duration(seconds: 10));
      if (response.statusCode != 200) {
        throw http.ClientException('SSE status ${response.statusCode}', uri);
      }
      retryDelay = const Duration(seconds: 2);

      final buffer = StringBuffer();
      await for (final line
          in response.stream
              .transform(utf8.decoder)
              .transform(const LineSplitter())
              // The backend pushes every 1.5 s; silence means the link is dead.
              .timeout(const Duration(seconds: 15))) {
        if (line.startsWith('data:')) {
          buffer.write(line.substring(5).trimLeft());
        } else if (line.isEmpty && buffer.isNotEmpty) {
          final raw = buffer.toString();
          buffer.clear();
          final decoded = jsonDecode(raw);
          if (decoded is Map<String, dynamic> && decoded['error'] == null) {
            yield decoded;
          }
        }
      }
    } catch (e) {
      yield {'__connection_error': e.toString()};
    } finally {
      client.close();
    }
    await Future<void>.delayed(retryDelay);
    if (retryDelay < const Duration(seconds: 20)) retryDelay *= 2;
  }
}
