import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:simulizi/custom_code/ui/secure_storage_health.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  const plugin = MethodChannel('plugins.it_nomads.com/flutter_secure_storage');
  const health = MethodChannel('szs/storage');
  const storage = FlutterSecureStorage();

  late Map<String, String> stored;
  late bool broken;
  late int resets;

  setUp(() {
    stored = {'ff_authToken': 'x'};
    broken = false;
    resets = 0;
    // Behaves like the Android plugin: when it cannot open the file it reports success and does nothing.
    messenger.setMockMethodCallHandler(plugin, (call) async {
      final key = call.arguments['key'];
      if (call.method == 'write' && !broken) stored[key] = call.arguments['value'];
      return call.method == 'read' && !broken ? stored[key] : null;
    });
    messenger.setMockMethodCallHandler(health, (call) async {
      resets++;
      stored.clear();
      broken = false;
      return true;
    });
  });

  test('leaves working storage alone', () async {
    expect(await SecureStorageHealth.repair(storage), isFalse);
    expect(resets, 0);
    expect(stored['ff_authToken'], 'x');
  });

  test('empties storage that cannot be opened, so it works again', () async {
    broken = true;
    expect(await SecureStorageHealth.repair(storage), isTrue);
    await storage.write(key: 'ff_isIntro', value: 'true');
    expect(await storage.read(key: 'ff_isIntro'), 'true');
  });

  test('does nothing on iPhone', () async {
    broken = true;
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    expect(await SecureStorageHealth.repair(storage), isFalse);
    debugDefaultTargetPlatformOverride = null;
    expect(resets, 0);
  });
}
