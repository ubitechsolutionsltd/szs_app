import '/custom_code/ui/app_palette.dart';
import '/custom_code/ui/app_tokens.dart';
import '/custom_code/ui/app_widgets.dart';
import '/custom_code/widgets/index.dart' as custom_widgets;
import '/components/custom_loading_indicator_widget.dart';
import '/custom_code/ui/motion.dart';
import '/flutter_flow/flutter_flow_theme.dart';
import '/flutter_flow/flutter_flow_util.dart';
import '/backend/schema/structs/index.dart';
import '/index.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'home_page_model.dart';
export 'home_page_model.dart';

class HomePageWidget extends StatefulWidget {
  const HomePageWidget({super.key});

  static String routeName = 'HomePage';
  static String routePath = '/homePage';

  @override
  State<HomePageWidget> createState() => _HomePageWidgetState();
}

class _HomePageWidgetState extends State<HomePageWidget> {
  late HomePageModel _model;

  final scaffoldKey = GlobalKey<ScaffoldState>();

  @override
  void initState() {
    super.initState();
    _model = createModel(context, () => HomePageModel());
  }

  @override
  void dispose() {
    _model.dispose();

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    context.watch<FFAppState>();

    return GestureDetector(
      onTap: () {
        FocusScope.of(context).unfocus();
        FocusManager.instance.primaryFocus?.unfocus();
      },
      child: Scaffold(
        key: scaffoldKey,
        backgroundColor: Colors.transparent,
        body: SafeArea(
          top: true,
          child: Stack(
            children: [
              Column(
                mainAxisSize: MainAxisSize.max,
                children: [
                  Reveal(index: 0, child: custom_widgets.HomeHeader()),
                  Expanded(
                    child: ListView(
                      padding: EdgeInsets.fromLTRB(
                        0,
                        12.0,
                        0,
                        24.0,
                      ),
                      scrollDirection: Axis.vertical,
                      children: [
                        Reveal(index: 1, child: custom_widgets.HomeHero()),
                        SizedBox(height: 24.0),
                        SectionHeader(
            title: FFLocalizations.of(context).getText(
              'tuwluj0n' /* Makundi */,
            ),
            actionLabel: FFLocalizations.of(context).getText(
              '61tzl2pc' /* Tazama zaidi */,
            ),
            onAction: () =>
                context.pushNamed(AllCategoriesPageWidget.routeName),
          ),
          SizedBox(height: 14.0),
          Reveal(index: 2, child: custom_widgets.HomeCategories()),
          SizedBox(height: 28.0),
          SectionHeader(
            title: FFLocalizations.of(context).getText(
              'awke62tg' /* Zinazobamba */,
            ),
            actionLabel: FFLocalizations.of(context).getText(
              'kz1r6p5g' /* Tazama zaidi */,
            ),
            onAction: () => context.pushNamed(QuickPicksPageWidget.routeName),
          ),
          SizedBox(height: 14.0),
          Reveal(index: 3, child: custom_widgets.HomeTrending()),
          SizedBox(height: 20.0),
          SectionHeader(
            title: FFLocalizations.of(context).getText(
              'kwqsy6cx' /* Waandishi */,
            ),
            actionLabel: FFLocalizations.of(context).getText(
              'x44p14fp' /* Tazama zaidi */,
            ),
            onAction: () =>
                context.pushNamed(FeaturedArtistsPageWidget.routeName),
          ),
          SizedBox(height: 14.0),
          Reveal(index: 4, child: custom_widgets.HomeAuthors()),
          SizedBox(height: 24.0),
                      ],
                    ),
                  ),

                ],
              ),
              wrapWithModel(
                model: _model.customLoadingIndicatorModel,
                updateCallback: () => safeSetState(() {}),
                child: CustomLoadingIndicatorWidget(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
