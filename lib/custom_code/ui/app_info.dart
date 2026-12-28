import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';

enum UpdateStatus { available, upToDate, unknown }

/// The installed version of the app and its page in the store (update, rating, sharing).
class AppInfo {
  AppInfo._();

  static const _channel = MethodChannel('szs/app');
  static const _androidId = 'com.ruhundwa.simulizisauti';
  static const _appleId = '6839284002';

  static bool get _isApple => defaultTargetPlatform == TargetPlatform.iOS;

  /// The store page, also used for sharing. Each platform only ever mentions its own store (App Review 2.3.10).
  static String get storeUrl =>
      _isApple ? 'https://apps.apple.com/app/id$_appleId' : 'https://play.google.com/store/apps/details?id=$_androidId';

  static Future<({String version, String build})?>? _installed;

  /// Version and build number of this installation, or null when the platform cannot tell.
  static Future<({String version, String build})?> installed() => _installed ??= _readInstalled();

  static Future<({String version, String build})?> _readInstalled() async {
    try {
      final info = await _channel.invokeMapMethod<String, Object?>('version');
      final version = '${info?['version'] ?? ''}';
      return version.isEmpty ? null : (version: version, build: '${info?['build'] ?? ''}');
    } catch (_) {
      return null;
    }
  }

  /// Android asks Google Play itself. That only works for a copy installed from Play; any other copy is [UpdateStatus.unknown].
  /// iOS compares with the version on the App Store.
  static Future<UpdateStatus> checkForUpdate({http.Client? client}) async {
    try {
      if (!_isApple) {
        final available = await _channel.invokeMethod<bool>('updateAvailable').timeout(const Duration(seconds: 15));
        if (available == null) return UpdateStatus.unknown;
        return available ? UpdateStatus.available : UpdateStatus.upToDate;
      }
      final mine = await installed();
      final url = Uri.parse('https://itunes.apple.com/lookup?id=$_appleId&country=tz');
      final response = await (client?.get(url) ?? http.get(url)).timeout(const Duration(seconds: 15));
      final results = (jsonDecode(response.body) as Map)['results'] as List;
      if (mine == null || results.isEmpty) return UpdateStatus.unknown;
      return isNewer('${results.first['version']}', mine.version) ? UpdateStatus.available : UpdateStatus.upToDate;
    } catch (_) {
      return UpdateStatus.unknown;
    }
  }

  /// Whether dotted version [a] is higher than [b]: 1.10.0 is newer than 1.9.
  @visibleForTesting
  static bool isNewer(String a, String b) {
    List<int> parts(String v) => v.split('.').map((p) => int.tryParse(p) ?? 0).toList();
    final x = parts(a), y = parts(b);
    for (var i = 0; i < x.length || i < y.length; i++) {
      final d = (i < x.length ? x[i] : 0) - (i < y.length ? y[i] : 0);
      if (d != 0) return d > 0;
    }
    return false;
  }

  /// Opens the store page. The stores' own rating pop-up is not used: it may silently show nothing, which must not
  /// happen after pressing a button.
  static Future<bool> openStore({bool review = false}) async {
    final url = _isApple && review ? '$storeUrl?action=write-review' : storeUrl;
    try {
      return await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
    } catch (_) {
      return false;
    }
  }
}
