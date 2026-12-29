// A small loopback server between the audio player and the media gate, so that seeking works while streaming.
//
// The live web server drops Content-Length from every audio answer. Without a length Android cannot seek (it starts
// over) and iOS refuses partial answers. The gate therefore repeats the file size in X-Media-Size, and this proxy
// turns it back into the standard headers the players need.
//
// just_audio's own StreamAudioSource could do this too, but it reads the whole file into memory at once. Here data is
// only fetched as fast as the player takes it, so a listener who stops early does not pay for the full episode.

import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';

class StreamProxy {
  StreamProxy();
  static final StreamProxy instance = StreamProxy();

  /// Links kept alive: the current episode and a few before it, as a player may still be closing the old one.
  static const _maxTargets = 4;

  final _targets = <String, _Target>{};
  final _random = Random.secure();
  HttpServer? _server;
  Future<HttpServer>? _starting;

  /// Returns a local address that streams [url] with working ranges.
  Future<Uri> register(Uri url, {Map<String, String> headers = const {}}) async {
    final server = await _ensureRunning();
    final key = List.generate(16, (_) => _random.nextInt(256).toRadixString(16).padLeft(2, '0')).join();
    _targets[key] = _Target(url, headers);
    while (_targets.length > _maxTargets) {
      _targets.remove(_targets.keys.first);
    }
    return Uri(scheme: 'http', host: '127.0.0.1', port: server.port, path: '/$key');
  }

  Future<void> close() async {
    final server = _server;
    _server = null;
    _targets.clear();
    await server?.close(force: true);
  }

  Future<HttpServer> _ensureRunning() async {
    final running = _server;
    if (running != null) return running;
    try {
      return await (_starting ??= _start());
    } finally {
      _starting = null;
    }
  }

  Future<HttpServer> _start() async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    _server = server;
    server.listen(
      (request) => unawaited(_handle(request)),
      onDone: () {
        if (identical(_server, server)) _server = null;
      },
      onError: (Object e) => debugPrint('Stream proxy: $e'),
    );
    return server;
  }

  Future<void> _handle(HttpRequest request) async {
    final response = request.response;
    final target = _targets[request.uri.path.replaceFirst('/', '')];
    if (target == null) {
      response.statusCode = HttpStatus.notFound;
      await response.close();
      return;
    }

    final client = HttpClient()
      ..autoUncompress = false
      ..connectionTimeout = const Duration(seconds: 20);
    var started = false;
    try {
      final range = request.headers.value(HttpHeaders.rangeHeader);
      final upstream = await client.openUrl(request.method, target.url);
      target.headers.forEach(upstream.headers.set);
      upstream.headers.set('X-Media-Range', '1');
      upstream.headers.set(HttpHeaders.acceptEncodingHeader, 'identity');
      if (range != null) upstream.headers.set(HttpHeaders.rangeHeader, range);
      final origin = await upstream.close();

      final reply = ProxyReply.from(
        status: origin.statusCode,
        requestedRange: range,
        contentRange: origin.headers.value(HttpHeaders.contentRangeHeader),
        mediaSize: int.tryParse(origin.headers.value('x-media-size') ?? ''),
        contentLength: origin.contentLength,
      );

      response.statusCode = reply.status;
      final type = origin.headers.value(HttpHeaders.contentTypeHeader);
      if (type != null) response.headers.set(HttpHeaders.contentTypeHeader, type);
      if (reply.seekable) response.headers.set(HttpHeaders.acceptRangesHeader, 'bytes');
      if (reply.contentRange != null) {
        response.headers.set(HttpHeaders.contentRangeHeader, reply.contentRange!);
      }
      response.contentLength = reply.length;
      response.bufferOutput = false;
      started = true;

      var gone = false;
      unawaited(response.done.then<void>((_) => gone = true, onError: (Object _) => gone = true));
      await for (final chunk in origin) {
        if (gone) break;
        response.add(chunk);
        await response.flush(); // waits until the player has taken the data
      }
      await response.close();
    } catch (e) {
      // The player went away (every seek does this) or the network dropped; it will ask again for the rest.
      if (!started) {
        debugPrint('Stream proxy could not reach the server: ${e.runtimeType}');
        response.statusCode = HttpStatus.badGateway;
      }
      try {
        await response.close();
      } catch (_) {}
    } finally {
      client.close(force: true);
    }
  }
}

class _Target {
  const _Target(this.url, this.headers);
  final Uri url;
  final Map<String, String> headers;
}

/// What the player is told, worked out from what the server answered.
class ProxyReply {
  const ProxyReply({required this.status, this.length = -1, this.contentRange, this.seekable = false});

  final int status;

  /// Bytes in this answer, or -1 when unknown.
  final int length;
  final String? contentRange;
  final bool seekable;

  static final _range = RegExp(r'^bytes (\d+)-(\d+)/');

  factory ProxyReply.from({
    required int status,
    String? requestedRange,
    String? contentRange,
    int? mediaSize,
    int contentLength = -1,
  }) {
    if (status == HttpStatus.partialContent) {
      final match = _range.firstMatch(contentRange ?? '');
      return ProxyReply(
        status: status,
        length: match == null ? contentLength : int.parse(match[2]!) - int.parse(match[1]!) + 1,
        contentRange: contentRange,
        seekable: true,
      );
    }
    if (status == HttpStatus.ok && mediaSize != null && mediaSize > 0) {
      // The server answers a range that covers the whole file with a plain 200; iOS expects a 206 to any range.
      return ProxyReply(
        status: requestedRange == null ? HttpStatus.ok : HttpStatus.partialContent,
        length: mediaSize,
        contentRange: requestedRange == null ? null : 'bytes 0-${mediaSize - 1}/$mediaSize',
        seekable: true,
      );
    }
    return ProxyReply(status: status, length: contentLength, contentRange: contentRange);
  }
}
