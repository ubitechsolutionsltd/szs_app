import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Android secure storage can hold data whose key is gone: the key stays on the phone, but a backup restored after a
/// reinstall brings the encrypted file back. The plugin then hides the failure, every read is empty and every write is
/// dropped, so the app forgets the login on each launch, for good. Emptying the file, which nothing can read any more,
/// makes it work again.
class SecureStorageHealth {
  SecureStorageHealth._();

  static const _channel = MethodChannel('szs/storage');
  static const _probe = 'szs_probe';

  /// Returns true when the storage was broken and has been emptied.
  static Future<bool> repair(FlutterSecureStorage storage) async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return false;
    // Two tries, so one hiccup of the phone's key store does not sign anyone out.
    if (await _works(storage) || await _works(storage)) return false;
    try {
      await _channel.invokeMethod<bool>('reset');
      debugPrint('Secure storage could not be read and was reset.');
      return true;
    } catch (e) {
      debugPrint('Secure storage reset failed: $e');
      return false;
    }
  }

  static Future<bool> _works(FlutterSecureStorage storage) async {
    try {
      await storage.write(key: _probe, value: '1');
      return await storage.read(key: _probe) == '1';
    } catch (_) {
      return false;
    }
  }
}
