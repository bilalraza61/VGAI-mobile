import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:vgai_mobile/core/sse_client.dart';

void main() {
  late HttpServer server;
  final seenAuth = <String?>[];

  setUp(() async {
    seenAuth.clear();
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((req) async {
      seenAuth.add(req.headers.value('authorization'));
      if (req.headers.value('authorization') != 'Bearer good') {
        req.response.statusCode = 401;
        await req.response.close();
        return;
      }
      req.response.headers.contentType = ContentType('text', 'event-stream');
      // One event split across chunks, then an error payload that must be skipped.
      req.response.write('data: {"n":');
      await req.response.flush();
      req.response.write(' 1}\n\n');
      req.response.write('data: ${jsonEncode({'error': 'boom'})}\n\n');
      req.response.write('data: {"n": 2}\n\n');
      await req.response.flush();
      await req.response.close();
    });
  });

  tearDown(() => server.close(force: true));

  Uri uri() => Uri.parse('http://127.0.0.1:${server.port}/stream/global');

  test('sends the bearer token and decodes events', () async {
    final events = await sseJsonStream(uri(), token: () => 'good')
        .where((e) => !e.containsKey('__connection_error'))
        .take(2)
        .toList()
        .timeout(const Duration(seconds: 10));
    expect(events.map((e) => e['n']), [1, 2]);
    expect(seenAuth.first, 'Bearer good');
  });

  test('reports a rejected token as a connection error', () async {
    final first = await sseJsonStream(uri(), token: () => 'bad')
        .first
        .timeout(const Duration(seconds: 10));
    expect(first['__connection_error'], contains('401'));
  });
}
