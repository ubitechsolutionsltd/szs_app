import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// What the app remembers between launches: that the introduction was shown, and the screen the user was on.
///
/// Kept in plain preferences, not in secure storage: nothing here is secret, and secure storage can become
/// unreadable (Android, after a reinstall that restored a backup), which made the introduction show on every launch.
class AppLaunch {
  AppLaunch._();

  static const _introKey = 'szs.introSeen';
  static const _screensKey = 'szs.lastScreens';

  static const home = '/homePage';
  static const tabs = {
    'HomePage': home,
    'ExplorePage': '/explorePage',
    'LibraryPage': '/libraryPage',
    'SettingPage': '/settingPage',
  };

  static const storyPath = '/storyDetailsPage';

  /// Screens that make sense on their own after a restart. Sign-in, password, payment and edit screens are left
  /// out on purpose: half-finished forms start again from the screen before them.
  static const _public = {
    '/homeSearchPage',
    '/allCategoriesPage',
    '/subCatListPage',
    '/quickPicksPage',
    '/viewAlbumPage',
    '/featuredArtistsPage',
    storyPath,
    '/aboutUsPage',
    '/helpPage',
    '/feedbackPage',
  };
  static const _signedIn = {'/notificationPage', '/myProfilePage', '/securityPage'};

  static SharedPreferences? _prefs;
  static bool _introSeen = false;
  static List<String> _live = const [];
  static String? _saved;

  /// Which tab was picked inside the tab screen opened at a given path (tabs switch without changing the route).
  static final Map<String, String> _picked = {};

  /// True while the last screens are being put back, so a story page opens without starting to play.
  static bool restoring = false;

  static bool get introSeen => _introSeen;

  static Future<void> init() async {
    try {
      _prefs = await SharedPreferences.getInstance();
      _introSeen = _prefs?.getBool(_introKey) ?? false;
      _saved = _prefs?.getString(_screensKey);
    } catch (e) {
      debugPrint('AppLaunch unavailable: $e');
    }
  }

  static Future<void> markIntroSeen() async {
    if (_introSeen) return;
    _introSeen = true;
    try {
      await _prefs?.setBool(_introKey, true);
    } catch (_) {}
  }

  /// Follows the router and saves the open screens whenever they change.
  static void track(GoRouter router) => router.routerDelegate.addListener(() {
        final configuration = router.routerDelegate.currentConfiguration;
        if (configuration.isEmpty) return;
        _live = [
          for (final match in configuration.matches)
            (match is ImperativeRouteMatch ? match.matches.uri : configuration.uri).toString(),
        ];
        _save();
      });

  /// The tab screen at [path] now shows [tab].
  static void tabShown(String? initialPage, String tab) {
    _picked[tabs[initialPage] ?? home] = tabs[tab] ?? home;
    _save();
  }

  static void _save() {
    final screens = screensToKeep(_live, picked: _picked);
    if (screens == null) return;
    final raw = jsonEncode(screens);
    if (raw == _saved) return;
    _saved = raw;
    unawaited(_prefs?.setString(_screensKey, raw).catchError((_) => false) ?? Future.value());
  }

  /// The part of the open screens worth reopening: the tab at the bottom, then the screens above it up to the first
  /// one that cannot be reopened. Null while the app is still starting, when there is nothing to save yet.
  @visibleForTesting
  static List<String>? screensToKeep(List<String> live, {Map<String, String> picked = const {}}) {
    if (live.isEmpty) return null;
    final paths = [for (final location in live) Uri.parse(location).path];
    if (const {'/', '/splashPage', '/onboardingPage'}.contains(paths.first)) return null;
    final base = paths.lastIndexWhere(tabs.containsValue);
    if (base < 0) return const [home];
    return [
      picked[paths[base]] ?? paths[base],
      ...live.skip(base + 1).takeWhile((l) => _reopens(Uri.parse(l).path, signedIn: true)),
    ];
  }

  static bool _reopens(String path, {required bool signedIn}) =>
      _public.contains(path) || (signedIn && _signedIn.contains(path));

  /// Screens to open at launch, bottom first. Always starts with a tab.
  static List<String> screensToOpen({required bool signedIn}) => parseSaved(_saved, signedIn: signedIn);

  @visibleForTesting
  static List<String> parseSaved(String? raw, {required bool signedIn}) {
    try {
      final saved = (jsonDecode(raw!) as List).cast<String>();
      if (!tabs.containsValue(saved.first)) return const [home];
      return [
        saved.first,
        ...saved.skip(1).takeWhile((l) => _reopens(Uri.parse(l).path, signedIn: signedIn)),
      ];
    } catch (_) {
      return const [home];
    }
  }
}
