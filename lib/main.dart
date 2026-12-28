import 'dart:async';

import 'package:provider/provider.dart';
import 'package:flutter/material.dart';

import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_web_plugins/url_strategy.dart';
import 'auth/firebase_auth/firebase_user_provider.dart';
import 'auth/firebase_auth/auth_util.dart';

import 'backend/api_requests/api_calls.dart';
import 'backend/firebase/firebase_config.dart';
import '/custom_code/actions/index.dart' as actions;
import '/custom_code/ui/app_components.dart';
import '/custom_code/ui/adaptive.dart';
import '/custom_code/ui/api_cache.dart';
import '/custom_code/ui/app_theme.dart';
import '/custom_code/ui/glass.dart';
import '/custom_code/ui/episode_unlock.dart';
import '/custom_code/ui/app_fx.dart';
import '/custom_code/ui/app_launch.dart';
import '/custom_code/ui/theme_mode_store.dart';
import '/custom_code/player/player_service.dart';
import '/custom_code/widgets/index.dart' as custom_widgets;
import 'flutter_flow/flutter_flow_util.dart';
import 'flutter_flow/internationalization.dart';
import 'index.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  GoRouter.optionURLReflectsImperativeAPIs = true;
  usePathUrlStrategy();

  await initFirebase();

  await FFLocalizations.initialize();

  final appState = FFAppState(); // Initialize FFAppState
  await appState.initializePersistedState();

  await ThemeModeStore.init();
  await AppFx.init();
  await AppLaunch.init();
  // Installs from before this flag moved out of secure storage.
  if (appState.isIntro) await AppLaunch.markIntroSeen();
  await ApiCache.init();

  await actions.initPlayer();
  // When playback advances to a locked episode and the balance already covers it, buy it with no dialog so
  // listening never stops to ask; otherwise the usual locked card/prompt is shown, unchanged.
  PlayerService.autoUnlock = EpisodeUnlock.silentUnlock;
  AppFx.isListening = () => PlayerService.instance.snapshot.value.playing;

  runApp(ChangeNotifierProvider(
    create: (context) => appState,
    child: MyApp(),
  ));
}

class MyApp extends StatefulWidget {
  // This widget is the root of your application.
  @override
  State<MyApp> createState() => _MyAppState();

  static _MyAppState of(BuildContext context) =>
      context.findAncestorStateOfType<_MyAppState>()!;
}

class _MyAppState extends State<MyApp> with WidgetsBindingObserver {
  // Swahili is the app's default; the language the user picked in Settings wins once stored.
  Locale? _locale = FFLocalizations.getStoredLocale() ?? const Locale('sw');

  ThemeMode _themeMode = ThemeModeStore.current;

  late AppStateNotifier _appStateNotifier;
  late GoRouter _router;
  Timer? _walletRefreshTimer;

  /// Keeps the coin balance current without needing a logout/login: refreshed
  /// periodically and whenever the app comes back to the foreground.
  Future<void> _refreshWalletCoins() async {
    if (!FFAppState().isLogin) return;
    try {
      final response = await GeneralGroup.meCall.call();
      final coin = GeneralGroup.loginCall.walletcoin(response.jsonBody);
      if (coin != null && coin != FFAppState().walletcoin) {
        if (coin > FFAppState().walletcoin) AppFx.coin();
        FFAppState().walletcoin = coin;
        FFAppState().update(() {});
      }
    } catch (_) {
      // Best-effort background refresh: a failed attempt just waits for the next tick.
    }
  }
  String getRoute([RouteMatch? routeMatch]) {
    final RouteMatch lastMatch =
        routeMatch ?? _router.routerDelegate.currentConfiguration.last;
    final RouteMatchList matchList = lastMatch is ImperativeRouteMatch
        ? lastMatch.matches
        : _router.routerDelegate.currentConfiguration;
    return matchList.uri.path;
  }

  List<String> getRouteStack() =>
      _router.routerDelegate.currentConfiguration.matches
          .map((e) => getRoute(e))
          .toList();
  late Stream<BaseAuthUser> userStream;

  @override
  void initState() {
    super.initState();

    WidgetsBinding.instance.addObserver(this);

    ThemeModeStore.notifier.addListener(() {
      if (mounted && ThemeModeStore.notifier.value != _themeMode) {
        safeSetState(() => _themeMode = ThemeModeStore.notifier.value);
      }
    });
    _appStateNotifier = AppStateNotifier.instance;
    _router = createRouter(_appStateNotifier);
    AppLaunch.track(_router);
    userStream = simuliziFirebaseUserStream()
      ..listen((user) {
        _appStateNotifier.update(user);
      });
    jwtTokenStream.listen((_) {});
    Future.delayed(
      Duration(milliseconds: 1000),
      () => _appStateNotifier.stopShowingSplashImage(),
    );

    _walletRefreshTimer = Timer.periodic(
      const Duration(seconds: 30),
      (_) => _refreshWalletCoins(),
    );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _refreshWalletCoins();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _walletRefreshTimer?.cancel();
    super.dispose();
  }

  void setLocale(String language) {
    safeSetState(() => _locale = createLocale(language));
    FFLocalizations.storeLocale(language);
  }

  void setThemeMode(ThemeMode mode) {
    ThemeModeStore.save(mode);
    safeSetState(() {
      _themeMode = mode;
    });
  }

  ThemeMode get themeMode => _themeMode;

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      debugShowCheckedModeBanner: false,
      title: trs('stories_label'),
      localizationsDelegates: [
        FFLocalizationsDelegate(),
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        FallbackMaterialLocalizationDelegate(),
        FallbackCupertinoLocalizationDelegate(),
      ],
      locale: _locale,
      supportedLocales: const [
        Locale('sw'),
        Locale('en'),
      ],
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: _themeMode,
      builder: (context, child) =>
          AuroraBackground(child: AdaptiveFrame(child: child ?? const SizedBox.shrink())),
      routerConfig: _router,
    );
  }
}

class NavBarPage extends StatefulWidget {
  NavBarPage({
    Key? key,
    this.initialPage,
    this.page,
    this.disableResizeToAvoidBottomInset = false,
  }) : super(key: key);

  final String? initialPage;
  final Widget? page;
  final bool disableResizeToAvoidBottomInset;

  @override
  _NavBarPageState createState() => _NavBarPageState();
}

/// This is the private State class that goes with NavBarPage.
class _NavBarPageState extends State<NavBarPage> {
  String _currentPageName = 'HomePage';
  late Widget? _currentPage;

  @override
  void initState() {
    super.initState();
    _currentPageName = widget.initialPage ?? _currentPageName;
    _currentPage = widget.page;
    AppLaunch.tabShown(widget.initialPage, _currentPageName);
  }

  @override
  Widget build(BuildContext context) {
    final tabs = {
      'HomePage': HomePageWidget(),
      'ExplorePage': ExplorePageWidget(),
      'LibraryPage': LibraryPageWidget(),
      'SettingPage': SettingPageWidget(),
    };
    final currentIndex = tabs.keys.toList().indexOf(_currentPageName);
    return Scaffold(
      backgroundColor: Colors.transparent,
      resizeToAvoidBottomInset: !widget.disableResizeToAvoidBottomInset,
      body: _currentPage ?? tabs[_currentPageName],
      bottomNavigationBar: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Persistent "now playing" bar (hidden when nothing is loaded).
          Padding(
            padding: const EdgeInsets.fromLTRB(12.0, 0.0, 12.0, 8.0),
            child: custom_widgets.MiniPlayerBar(),
          ),
          AppBottomNav(
            currentIndex: currentIndex < 0 ? 0 : currentIndex,
            onSelected: (i) => safeSetState(() {
              _currentPage = null;
              _currentPageName = tabs.keys.toList()[i];
              AppLaunch.tabShown(widget.initialPage, _currentPageName);
            }),
            items: [
              AppNavItem(
                icon: Icons.home_outlined,
                selectedIcon: Icons.home_rounded,
                label: FFLocalizations.of(context).getText('9zuihdkf' /* Mwanzo */),
              ),
              AppNavItem(
                icon: Icons.search_rounded,
                selectedIcon: Icons.search_rounded,
                label: FFLocalizations.of(context).getText('1izax02y' /* Tafuta */),
              ),
              AppNavItem(
                icon: Icons.library_music_outlined,
                selectedIcon: Icons.library_music_rounded,
                label: FFLocalizations.of(context).getText('ztt7zgno' /* Maktaba */),
              ),
              AppNavItem(
                icon: Icons.settings_outlined,
                selectedIcon: Icons.settings_rounded,
                label: FFLocalizations.of(context).getText('e46mrzzy' /* Mpangilio */),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
