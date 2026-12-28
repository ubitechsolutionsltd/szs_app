import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:simulizi/custom_code/ui/app_info.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('szs/app');
  final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  void native(Object? Function() update) => messenger.setMockMethodCallHandler(
      channel, (call) async => call.method == 'version' ? {'version': '1.0.0', 'build': '6'} : update());

  tearDown(() => debugDefaultTargetPlatformOverride = null);

  test('versions are compared as numbers', () {
    expect(AppInfo.isNewer('1.10.0', '1.9'), isTrue);
    expect(AppInfo.isNewer('1.0.1', '1.0.0'), isTrue);
    expect(AppInfo.isNewer('1.0', '1.0.0'), isFalse);
    expect(AppInfo.isNewer('1.0.0', '1.2'), isFalse);
  });

  test('Android reports what Google Play says, and unknown when Play cannot tell', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    native(() => true);
    expect(await AppInfo.checkForUpdate(), UpdateStatus.available);
    native(() => false);
    expect(await AppInfo.checkForUpdate(), UpdateStatus.upToDate);
    native(() => throw PlatformException(code: 'update'));
    expect(await AppInfo.checkForUpdate(), UpdateStatus.unknown);
  });

  test('iOS compares with the App Store, and is unknown while the app is not listed', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    native(() => null);
    Future<UpdateStatus> check(String body) => AppInfo.checkForUpdate(client: MockClient((_) async => http.Response(body, 200)));
    expect(await check('{"results":[{"version":"1.0.1"}]}'), UpdateStatus.available);
    expect(await check('{"results":[{"version":"1.0.0"}]}'), UpdateStatus.upToDate);
    expect(await check('{"results":[]}'), UpdateStatus.unknown);
    expect(AppInfo.storeUrl, isNot(contains('google')));
  });
}
