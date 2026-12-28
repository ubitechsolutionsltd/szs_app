import 'dart:async';

import '/backend/api_requests/api_calls.dart';
import '/backend/schema/structs/index.dart';
import '/custom_code/ui/app_fx.dart';
import '/custom_code/ui/app_launch.dart';
import '/custom_code/ui/app_logo.dart';
import '/custom_code/ui/app_tokens.dart';
import '/custom_code/ui/motion.dart';
import '/custom_code/ui/wave_background.dart';
import '/flutter_flow/flutter_flow_util.dart';
import '/index.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:provider/provider.dart';
import 'splash_page_model.dart';
export 'splash_page_model.dart';

class SplashPageWidget extends StatefulWidget {
  const SplashPageWidget({super.key});

  static String routeName = 'SplashPage';
  static String routePath = '/splashPage';

  @override
  State<SplashPageWidget> createState() => _SplashPageWidgetState();
}

class _SplashPageWidgetState extends State<SplashPageWidget> {
  late SplashPageModel _model;

  final scaffoldKey = GlobalKey<ScaffoldState>();

  @override
  void initState() {
    super.initState();
    _model = createModel(context, () => SplashPageModel());

    SchedulerBinding.instance.addPostFrameCallback((_) => _open());
  }

  /// Every launch plays the animated welcome. The first one then shows the introduction, later ones go back to the
  /// screen the user was on (prepared while the animation runs).
  Future<void> _open() async {
    AppFx.welcome();
    final welcome = Future.delayed(const Duration(milliseconds: 2200));
    if (!AppLaunch.introSeen) {
      await welcome;
      if (mounted) context.goNamed(OnboardingPageWidget.routeName);
      return;
    }

    // Browsing is open to everyone; login is only required for actions that need an account (bookmarking, following,
    // buying an episode).
    if (!FFAppState().isLogin) FFAppState().skipUser = true;

    final screens = await Future.wait(
      AppLaunch.screensToOpen(signedIn: FFAppState().isLogin).map(_refreshStory),
    );
    await welcome;
    if (!mounted) return;
    final router = GoRouter.of(context);
    AppLaunch.restoring = true;
    router.go(screens.first);
    for (final screen in screens.skip(1)) {
      unawaited(router.push(screen));
    }
    // The page reads the flag while it is first built, which happens in the next frame or two.
    Future.delayed(const Duration(seconds: 1), () => AppLaunch.restoring = false);
  }

  /// A saved story carries its episode list, but prices and purchases may have changed since: ask again, and keep the
  /// saved list when offline or slow.
  Future<String> _refreshStory(String location) async {
    final uri = Uri.parse(location);
    if (uri.path != AppLaunch.storyPath) return location;
    try {
      final story = StoryStruct.fromSerializableMap(jsonDecode(uri.queryParameters['story']!));
      final response = await GeneralGroup.episodesAudioByContentCall
          .call(contentId: '${story.id}', userId: FFAppState().userid)
          .timeout(const Duration(seconds: 3));
      final episodes = getJsonField(response.jsonBody, r'''$.result''');
      if (!response.succeeded || episodes is! List) return location;
      return uri.replace(queryParameters: {
        ...uri.queryParameters,
        'episodes': jsonEncode(episodes),
      }).toString();
    } catch (_) {
      return location;
    }
  }

  @override
  void dispose() {
    _model.dispose();

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    context.watch<FFAppState>();

    return Scaffold(
      key: scaffoldKey,
      backgroundColor: AppTokens.brandPrimary,
      body: WaveBackground(
        child: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24.0),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SoundRings(
                    reach: 120.0,
                    radius: 34.0,
                    child: TweenAnimationBuilder<double>(
                      tween: Tween(begin: reduceMotion(context) ? 1.0 : 0.4, end: 1.0),
                      duration: const Duration(milliseconds: 1100),
                      curve: Curves.elasticOut,
                      builder: (_, t, child) => Transform.scale(scale: t, child: child),
                      child: Container(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(34.0),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.22),
                              blurRadius: 30.0,
                              offset: const Offset(0, 12),
                            ),
                          ],
                        ),
                        child: const AppLogo(size: 116.0, radius: 34.0),
                      ),
                    ),
                  ),
                  const SizedBox(height: 34.0),
                  const Reveal(
                    index: 4,
                    child: Text(
                      'Simulizi za Sauti',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontFamily: AppTokens.fontFamily,
                        color: Colors.white,
                        fontSize: 34.0,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.8,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8.0),
                  Reveal(
                    index: 7,
                    child: Text(
                      trs('about_tagline'),
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontFamily: AppTokens.fontFamily,
                        color: Colors.white.withValues(alpha: 0.9),
                        fontSize: 17.0,
                      ),
                    ),
                  ),
                  const SizedBox(height: 44.0),
                  const SoundBars(size: 34.0, bars: 5),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
