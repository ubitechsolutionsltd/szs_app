import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:simulizi/custom_code/player/stream_proxy.dart';

final audio = List<int>.generate(200000, (i) => (i * 7) % 251);

/// Behaves like the live host: ranges only with X-Media-Range, always chunked, size only in X-Media-Size.
Future<HttpServer> fakeGate({bool oldServer = false, void Function(HttpRequest)? onRequest}) async {
  final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
  server.listen((request) async {
    onRequest?.call(request);
    final r = request.response..headers.set('content-type', 'audio/mpeg');
    if (!oldServer) r.headers.set('X-Media-Size', '${audio.length}');
    final match = RegExp(r'^bytes=(\d+)-(\d*)$').firstMatch(request.headers.value('range') ?? '');
    var body = audio;
    if (!oldServer && match != null && request.headers.value('X-Media-Range') == '1') {
      final start = int.parse(match[1]!);
      final end = match[2]!.isEmpty ? audio.length - 1 : int.parse(match[2]!);
      if (start > 0 || end < audio.length - 1) {
        r.statusCode = 206;
        r.headers.set('content-range', 'bytes $start-$end/${audio.length}');
        body = audio.sublist(start, end + 1);
      }
    }
    r.add(body);
    await r.close();
  });
  return server;
}

Future<(HttpClientResponse, List<int>)> fetch(Uri uri, {String? range}) async {
  final client = HttpClient();
  final request = await client.getUrl(uri);
  if (range != null) request.headers.set('range', range);
  final response = await request.close();
  final bytes = [await for (final c in response) ...c];
  client.close(force: true);
  return (response, bytes);
}

void main() {
  late HttpServer gate;
  late StreamProxy proxy;
  Uri gateUrl() => Uri.parse('http://127.0.0.1:${gate.port}/api/media/token');

  setUp(() => proxy = StreamProxy());
  tearDown(() async {
    await proxy.close();
    await gate.close(force: true);
  });

  test('the first request learns the size, so the player can seek', () async {
    gate = await fakeGate();
    final (response, bytes) = await fetch(await proxy.register(gateUrl()));
    expect(response.statusCode, 200);
    expect(response.contentLength, audio.length);
    expect(response.headers.value('accept-ranges'), 'bytes');
    expect(bytes, audio);
  });

  test('seeking gets the bytes from that place, with an exact length', () async {
    gate = await fakeGate();
    final uri = await proxy.register(gateUrl());
    final (response, bytes) = await fetch(uri, range: 'bytes=150000-');
    expect(response.statusCode, 206);
    expect(response.contentLength, 50000);
    expect(response.headers.value('content-range'), 'bytes 150000-199999/200000');
    expect(bytes, audio.sublist(150000));

    final (back, backBytes) = await fetch(uri, range: 'bytes=1000-1099');
    expect(back.contentLength, 100);
    expect(backBytes, audio.sublist(1000, 1100));
  });

  test('a range over the whole file is answered as 206, as iOS expects', () async {
    gate = await fakeGate();
    final (response, bytes) = await fetch(await proxy.register(gateUrl()), range: 'bytes=0-');
    expect(response.statusCode, 206);
    expect(response.headers.value('content-range'), 'bytes 0-199999/200000');
    expect(bytes.length, audio.length);
  });

  test('a server without the new headers still plays from the start', () async {
    gate = await fakeGate(oldServer: true);
    final (response, bytes) = await fetch(await proxy.register(gateUrl()), range: 'bytes=5000-');
    expect(response.statusCode, 200);
    expect(bytes, audio);
  });

  test('passes the login header on and refuses unknown addresses', () async {
    String? auth;
    gate = await fakeGate(onRequest: (r) => auth = r.headers.value('authorization'));
    final uri = await proxy.register(gateUrl(), headers: {'Authorization': 'Bearer t'});
    await fetch(uri, range: 'bytes=0-1');
    expect(auth, 'Bearer t');
    final (response, _) = await fetch(uri.replace(path: '/guess'));
    expect(response.statusCode, 404);
  });

  test('stops downloading when the player goes away', () async {
    var sent = 0;
    final closed = Completer<void>();
    gate = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    gate.listen((request) async {
      final r = request.response..headers.set('X-Media-Size', '100000000');
      unawaited(r.done.then<void>((_) {}, onError: (_) {}));
      try {
        while (sent < 100000000) {
          r.add(List.filled(100000, 1));
          sent += 100000;
          await r.flush();
        }
        await r.close();
      } catch (_) {}
      closed.complete();
    });
    final client = HttpClient();
    final response = await (await client.getUrl(await proxy.register(gateUrl()))).close();
    final sub = response.listen(null);
    await Future<void>.delayed(const Duration(milliseconds: 50));
    sub.pause();
    await Future<void>.delayed(const Duration(milliseconds: 500));
    final whilePaused = sent;
    await Future<void>.delayed(const Duration(milliseconds: 500));
    expect(sent, whilePaused, reason: 'a paused player must not keep downloading');
    client.close(force: true);
    await Future<void>.delayed(const Duration(milliseconds: 500));
    expect(sent, lessThan(100000000));
  });

  test('unreachable server gives an error, not a hang', () async {
    gate = await fakeGate();
    final (response, _) = await fetch(await proxy.register(Uri.parse('http://127.0.0.1:1/x')));
    expect(response.statusCode, 502);
  });
}
