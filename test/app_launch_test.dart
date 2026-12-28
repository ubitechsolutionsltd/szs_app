import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:simulizi/custom_code/ui/app_launch.dart';

void main() {
  const story = '/storyDetailsPage?story=%7B%22id%22%3A7%7D&episodes=%5B%5D';

  test('the introduction is remembered after it was shown once', () async {
    SharedPreferences.setMockInitialValues({});
    await AppLaunch.init();
    expect(AppLaunch.introSeen, isFalse);
    await AppLaunch.markIntroSeen();
    await AppLaunch.init(); // next launch
    expect(AppLaunch.introSeen, isTrue);
  });

  group('screensToKeep', () {
    test('keeps the tab and the screens above it', () {
      expect(AppLaunch.screensToKeep(['/homePage', '/allCategoriesPage', story]),
          ['/homePage', '/allCategoriesPage', story]);
    });

    test('uses the tab picked inside the tab screen', () {
      expect(AppLaunch.screensToKeep(['/homePage'], picked: {'/homePage': '/libraryPage'}), ['/libraryPage']);
    });

    test('saves nothing while the app is starting', () {
      expect(AppLaunch.screensToKeep([]), isNull);
      expect(AppLaunch.screensToKeep(['/']), isNull);
      expect(AppLaunch.screensToKeep(['/onboardingPage']), isNull);
    });

    test('stops at sign-in and form screens', () {
      expect(AppLaunch.screensToKeep(['/settingPage', '/loginPage', '/signupPage']), ['/settingPage']);
      expect(AppLaunch.screensToKeep(['/homePage', '/myProfilePage', '/editProfilePage']),
          ['/homePage', '/myProfilePage']);
      expect(AppLaunch.screensToKeep(['/loginPage']), ['/homePage']);
    });

    test('drops what is under a tab opened after signing in', () {
      expect(AppLaunch.screensToKeep(['/homePage', '/loginPage', '/homePage', story]), ['/homePage', story]);
    });
  });

  group('parseSaved', () {
    test('opens what was saved', () {
      expect(AppLaunch.parseSaved('["/libraryPage","$story"]', signedIn: false), ['/libraryPage', story]);
    });

    test('hides account screens after signing out', () {
      expect(AppLaunch.parseSaved('["/settingPage","/myProfilePage"]', signedIn: false), ['/settingPage']);
      expect(AppLaunch.parseSaved('["/settingPage","/myProfilePage"]', signedIn: true),
          ['/settingPage', '/myProfilePage']);
    });

    test('falls back to Home for anything unusable', () {
      for (final raw in [null, '', '{}', '[]', '[1]', '["/loginPage"]']) {
        expect(AppLaunch.parseSaved(raw, signedIn: true), ['/homePage'], reason: '$raw');
      }
    });
  });
}
