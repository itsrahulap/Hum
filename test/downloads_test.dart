import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hum/downloads.dart';

void main() {
  test('accepts audio files and rejects web pages', () async {
    expect(audioUrl('listen example.com/a.mp3')?.host, 'example.com');
    expect(audioUrl('file:///etc/passwd'), isNull);
    expect(safeFileName('../a:b', 'mp3'), 'a b.mp3');

    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((request) {
      final page = request.uri.path == '/page';
      request.response.headers.contentType = page ? ContentType.html : ContentType('audio', 'mpeg');
      request.response.contentLength = 3;
      request.response.add([1, 2, 3]);
      request.response.close();
    });
    final client = HttpClient();
    final base = 'http://127.0.0.1:${server.port}';
    final file = await lookUp(client, Uri.parse('$base/Ocean%20Road.mp3'));
    expect([file.name, file.extension, file.size], ['Ocean Road', 'mp3', 3]);
    expect((await lookUp(client, Uri.parse('$base/stream'))).extension, 'mp3');
    await expectLater(lookUp(client, Uri.parse('$base/page')), throwsA(isA<LinkError>()));
    client.close(force: true);
    await server.close(force: true);
  });
}
