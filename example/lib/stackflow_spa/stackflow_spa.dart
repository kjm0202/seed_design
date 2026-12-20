import 'dart:async' show scheduleMicrotask;
import 'dart:math' as math;
import 'dart:ui' show SemanticsRole;

import 'package:flutter/foundation.dart'
    show ValueListenable, defaultTargetPlatform;
import 'package:flutter/gestures.dart'
    show
        Drag,
        DragEndDetails,
        DragStartDetails,
        DragUpdateDetails,
        PointerScrollEvent;
import 'package:flutter/rendering.dart' show RenderAbstractViewport;
import 'package:flutter/services.dart'
    show KeyDownEvent, KeyRepeatEvent, LogicalKeyboardKey, SystemUiOverlayStyle;

import 'package:material_ui/material_ui.dart';
import 'package:seed_design/seed_design.dart';

import 'alert_dialog_step.dart';
import 'diagnostic_pages.dart';
import 'display_pages.dart';
import 'extra_pages.dart';
import 'flutter_example_pages.dart';
import 'forms_pages.dart';
import 'navigation_pages.dart';
import 'overlay_pages.dart';
import 'react33_pages.dart';
import 'iacvt_pages.dart';
import 'rendering_examples.dart';
import 'screen_pages.dart';
import 'showcase_grid.dart';
import 'spa_catalog.dart';
import 'spa_paths.dart';
import 'spa_types.dart';
import 'spa_routes.dart';
import 'spa_history.dart';
import 'demo_pages.dart';
import 'plugin_basic_browser_stub.dart'
    if (dart.library.js_interop) 'plugin_basic_browser_web.dart'
    as plugin_basic_browser;

/// The official stackflow-spa `theme.ts` rule, applied to the whole web app:
/// `/iphone|ipad|ipod/i.test(navigator.userAgent) ? "cupertino" : "android"`.
///
/// Returns null on native, where Flutter's adaptive platform stays in charge.
/// On the web Flutter's own platform guess is not the official rule: it reads
/// `navigator.platform` and reports iOS for a "Mac*" platform with more than
/// two touch points (e.g. a Mac browser emulating a phone), which would center
/// every SeedTopNavigation title. The result becomes [ThemeData.platform], so
/// everything that follows `Theme.of(context).platform` uses the official
/// theme.
TargetPlatform? _spaOfficialWebPlatform(String? debugBrowserUserAgentOverride) {
  final browserUserAgent =
      debugBrowserUserAgentOverride ??
      plugin_basic_browser.readBrowserUserAgent();
  if (browserUserAgent == null) return null;
  return RegExp(
        r'iphone|ipad|ipod',
        caseSensitive: false,
      ).hasMatch(browserUserAgent)
      ? TargetPlatform.iOS
      : TargetPlatform.android;
}

// The React SPA styles body with bg.layerDefault (global.css). Restrict this
// fallback to the example; the library's public scaffold default is unchanged.
ThemeData _spaTheme(SeedThemeData seed, {TargetPlatform? platform}) {
  final theme = seed.toThemeData();
  return theme.copyWith(
    platform: platform,
    scaffoldBackgroundColor: seed.colorScheme.bg.layerDefault,
    // React's unstyled 16px Wanted Sans body text uses a 20px line box in
    // Chromium ("normal"); the 19px Flutter approximation shortened a
    // two-line PopoverBody by 2px. Keep the correction in the SPA fixture.
    textTheme: theme.textTheme.copyWith(
      bodyMedium: theme.textTheme.bodyLarge?.copyWith(
        height: 20 / 16,
        color: seed.colorScheme.isDark ? Colors.white : Colors.black,
      ),
    ),
  );
}

// React screens without AppBarLeft, whose root titles stay at the page gutter.
const _activitiesWithoutAppBarLeft = {
  'ActivityCodegenTest',
  'ActivityAlertDialogStep',
  'ActivityBottomSheetStep',
  'ActivityMenuSheetStep',
  'ActivityArticlePreventDrag',
  'ActivityArticlePreventPull',
  'ActivityPullToRefreshPreventPull',
  'ActivityPullToRefreshPreview',
  'ActivityPullToRefreshTabs',
  'ActivityResultSectionCtaProgressCircle',
};

// React screens that show no Home action in their AppBar.
const _activitiesWithoutHomeAction = {
  'ActivityForm',
  'ActivityArticlePreventDrag',
  'ActivityArticlePreventPull',
  'ActivityBottomSheetWithAlertDialogStep',
  'ActivityChipTabsSwipeDisabled',
  'ActivityE2ETextareaAutoresizeScroll',
  'ActivityFontMultiplierLayout',
  'ActivityPagination',
  'ActivityPullToRefreshPreventPull',
  'ActivityPullToRefreshPreview',
  'ActivityPullToRefreshTabs',
  'ActivityResultSection',
  'ActivityResultSectionCtaProgressCircle',
  'ActivitySafeAreaBleed',
  'ActivitySelect',
  'ActivitySwipeBackKeyboard',
  'ActivityTypographyScale',
};

/// Standalone example of the React Stackflow SPA, using Flutter's Navigator
/// to support named routes, push/replace/pop and the native back gesture.
class StackflowSpaApp extends StatefulWidget {
  const StackflowSpaApp({
    super.key,
    this.onBrowserBack,
    this.previewObserver,
    this.debugBrowserUserAgentOverride,
  });

  /// History command supplied by the web entry point. Embedded instances
  /// without their own browser history use route replacement.
  final VoidCallback? onBrowserBack;

  /// Reports named activities when the example runs inside a preview frame.
  final NavigatorObserver? previewObserver;

  /// Example-only test seam: model a browser userAgent independently from
  /// Flutter's engine platform in widget tests without launching Chrome.
  /// Production routes read the real UA and never set this parameter.
  final String? debugBrowserUserAgentOverride;

  @override
  State<StackflowSpaApp> createState() => _StackflowSpaAppState();
}

class _StackflowSpaAppState extends State<StackflowSpaApp> {
  final _showGrid = ValueNotifier(false);
  final ValueNotifier<ThemeMode> _themeMode = ValueNotifier(ThemeMode.system);
  SeedSnackbarController _snackbarController = SeedSnackbarController(
    strategy: SeedSnackbarStrategy.immediate,
  );
  late final _history = SpaHistoryDelegate(
    onGenerateRoute: _generateRoute,
    onBrowserBack: widget.onBrowserBack,
    previewObserver: widget.previewObserver,
    onExternalUrlNavigation: _resetExternalSnackbar,
  );

  void _resetExternalSnackbar() {
    if (!mounted) return;
    final oldController = _snackbarController;
    // Replacing just the controller leaves the actual Navigator/Activity
    // tree mounted while discarding an old paused/hovered toast and queue.
    setState(() {
      _snackbarController = SeedSnackbarController(
        strategy: SeedSnackbarStrategy.immediate,
      );
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      oldController.dispose();
    });
  }

  void _setThemeMode(ThemeMode mode) {
    setState(() => _themeMode.value = mode);
  }

  @override
  void dispose() {
    _history.dispose();
    _snackbarController.dispose();
    _showGrid.dispose();
    _themeMode.dispose();
    super.dispose();
  }

  /// Null on native; see [_spaOfficialWebPlatform].
  late final TargetPlatform? _officialPlatform = _spaOfficialWebPlatform(
    widget.debugBrowserUserAgentOverride,
  );

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: 'SEED Design Stackflow SPA',
      locale: const Locale('ko'),
      supportedLocales: const [Locale('ko'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      routerDelegate: _history,
      routeInformationParser: const SpaHistoryParser(),
      debugShowCheckedModeBanner: false,
      theme: _spaTheme(
        SeedThemeData.light(fontFamily: 'WantedSans'),
        platform: _officialPlatform,
      ),
      darkTheme: _spaTheme(
        SeedThemeData.dark(fontFamily: 'WantedSans'),
        platform: _officialPlatform,
      ),
      themeMode: _themeMode.value,
      builder: (context, child) => Material(
        type: MaterialType.transparency,
        child: SeedSnackbarProvider(
          controller: _snackbarController,
          strategy: SeedSnackbarStrategy.immediate,
          // Root modal Activities have no page beneath their backdrop.
          child: AnnotatedRegion<SystemUiOverlayStyle>(
            // Restore the app theme when a route with its own style leaves.
            value: Theme.of(context).brightness == Brightness.dark
                ? SystemUiOverlayStyle.light
                : SystemUiOverlayStyle.dark,
            child: ColoredBox(
              color: context.seedColor.bg.layerDefault,
              child: ScrollConfiguration(
                behavior: ScrollConfiguration.of(context)
                    .copyWith(scrollbars: false),
                child: ShowcaseGrid(
                  showGrid: _showGrid,
                  child: child ?? const SizedBox.shrink(),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Route<dynamic> _generateRoute(RouteSettings settings) {
    final routeUri = Uri.tryParse(settings.name ?? '/');
    final rawPath = routeUri?.path ?? '/';
    final requested = rawPath.length > 1 && rawPath.endsWith('/')
        ? rawPath.substring(0, rawPath.length - 1)
        : rawPath;
    final activity = spaPathActivities[requested] ?? 'ActivityNotFound';
    final arguments =
        settings.arguments ??
        (routeUri == null
            ? null
            : SpaHistoryParser.routeFromUri(routeUri).arguments);
    final forceCupertino =
        activity == 'ActivityAppBarSlot' ||
        activity == 'ActivitySwipeBackKeyboard';
    final content = Actions(
      actions: {
        NextFocusIntent: _NextVisibleAction(),
        PreviousFocusIntent: _PreviousVisibleAction(),
      },
      child: _SpaActivityPage(
        activity: activity,
        arguments: arguments,
        themeMode: _themeMode,
        onThemeModeChanged: _setThemeMode,
      ),
    );
    final page = forceCupertino
        ? Builder(
            builder: (context) => Theme(
              data: Theme.of(context).copyWith(platform: TargetPlatform.iOS),
              child: content,
            ),
          )
        : content;
    if (activity == 'ActivityBottomSheetModalTest') {
      return _ModalTestHostRoute(settings: settings, page: page);
    }
    if (spaModalActivities.contains(activity)) {
      // The activity only hosts an independently animated sheet/dialog. An
      // opaque page beneath that modal would hide every retained parent layer.
      return PageRouteBuilder<Object?>(
        settings: settings,
        opaque: false,
        transitionDuration: Duration.zero,
        reverseTransitionDuration: Duration.zero,
        pageBuilder: (_, _, _) => page,
      );
    }
    // This State sits above MaterialApp's Theme, so use the official web
    // platform directly. React's theme.ts: cupertino on iPhone/iPad/iPod,
    // android everywhere else.
    final platform = _officialPlatform ?? defaultTargetPlatform;
    final cupertino = forceCupertino || platform == TargetPlatform.iOS;
    if (activity == 'ActivityAnimateFalseTest') {
      return SpaCupertinoRoute<Object?>(
        settings: settings,
        swipeBackEnabled: cupertino,
        animateEntrance: arguments is! Map || arguments['animate'] != false,
        builder: (_) => page,
      );
    }
    final Object? requestedStyle =
        (arguments is Map ? arguments['transitionStyle'] : null) ??
        (cupertino ? 'slideFromRightIOS' : 'fadeFromBottomAndroid');
    if (requestedStyle == 'slideFromRightIOS') {
      return SpaCupertinoRoute<Object?>(
        settings: settings,
        swipeBackEnabled: cupertino,
        builder: (_) => page,
      );
    }
    if (requestedStyle == 'fadeFromBottomAndroid' ||
        requestedStyle == 'fadeIn') {
      return SpaFadeRoute<Object?>(
        settings: settings,
        pageBuilder: (_, _, _) => page,
        swipeBackEnabled: cupertino,
        fromBottom: requestedStyle == 'fadeFromBottomAndroid',
      );
    }
    if (requestedStyle is String) {
      final duration = Duration(
        milliseconds: platform == TargetPlatform.iOS ? 350 : 300,
      );
      return PageRouteBuilder<Object?>(
        settings: settings,
        transitionDuration: duration,
        reverseTransitionDuration: duration,
        pageBuilder: (_, _, _) => page,
        transitionsBuilder: (_, animation, _, child) => SlideTransition(
          position: animation
              .drive(CurveTween(curve: Curves.easeOutCubic))
              .drive(Tween(begin: const Offset(1, 0), end: Offset.zero)),
          child: child,
        ),
      );
    }
    return MaterialPageRoute<Object?>(settings: settings, builder: (_) => page);
  }
}

// Only the sheet's own route should block Home while modal is true. Even a
// non-opaque PageRoute has a barrier, and its transparent Scaffold takes hits.
class _ModalTestHostRoute extends PageRouteBuilder<Object?> {
  _ModalTestHostRoute({required super.settings, required Widget page})
    : super(
        opaque: false,
        transitionDuration: Duration.zero,
        reverseTransitionDuration: Duration.zero,
        pageBuilder: (_, _, _) => IgnorePointer(child: page),
      );

  @override
  Widget buildModalBarrier() => const SizedBox.shrink();
}

// Flutter's Tab actions reveal just the edge in the direction of travel.
// After wrapping from a pinned button the control can be beyond the other
// edge. Let Flutter choose the target, then reveal it on either side.
bool _traverse(bool Function() move) {
  final before = primaryFocus;
  if (!move()) return false;
  // The focus manager commits the new target in a microtask.
  scheduleMicrotask(() {
    final target = primaryFocus;
    if (target == null ||
        target == before ||
        target is FocusScopeNode ||
        target.nearestScope != before?.nearestScope) {
      return;
    }
    final context = target.context;
    if (context == null || !context.mounted) return;
    final position = Scrollable.maybeOf(context, axis: Axis.vertical)?.position;
    if (position == null || !position.hasViewportDimension) return;

    // A RangeSlider thumb has a zero-sized focus node inside the track.
    var box = context.findRenderObject();
    var node = target;
    while (box is RenderBox && box.hasSize && box.size.isEmpty) {
      final parent = node.parent;
      if (parent == null || parent is FocusScopeNode) return;
      node = parent;
      box = parent.context?.findRenderObject();
    }
    if (box is! RenderBox ||
        !box.attached ||
        !box.hasSize ||
        box.size.height > position.viewportDimension) {
      return;
    }
    const bottom = SeedScrollFogPlacement.bottom;
    final mask = context.findAncestorWidgetOfExactType<SeedScrollFogMask>();
    final fog = mask != null && mask.placement.contains(bottom)
        ? (mask.sizes[bottom] ?? mask.size)
        : 0.0;
    final demo = context.findAncestorWidgetOfExactType<SpaDemoScrollView>();
    final home = context.findAncestorStateOfType<_SpaHomePageState>();
    final top =
        home != null &&
            context.findAncestorWidgetOfExactType<SeedListItem>() != null
        ? math.min(
            home._gridFocusInset,
            position.viewportDimension - box.size.height,
          )
        : 0.0;
    final height = math.min(
      box.size.height + top + fog + (demo?.pinnedBottom ?? 0),
      position.viewportDimension,
    );
    final control = box;
    final rect = Rect.fromLTWH(0, -top, control.size.width, height);
    control.showOnScreen(rect: rect);
    if (demo != null) {
      // Wrapping to the last control can replace an estimated extent with
      // the measured height of the lazy sections in the next layout.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (target == primaryFocus && context.mounted && control.attached) {
          control.showOnScreen(rect: rect);
        }
      });
    }
  });
  return true;
}

class _NextVisibleAction extends NextFocusAction {
  @override
  bool invoke(NextFocusIntent intent) => _traverse(() => super.invoke(intent));
}

class _PreviousVisibleAction extends PreviousFocusAction {
  @override
  bool invoke(PreviousFocusIntent intent) =>
      _traverse(() => super.invoke(intent));
}

class _SpaActivityPage extends StatelessWidget {
  const _SpaActivityPage({
    required this.activity,
    required this.themeMode,
    required this.onThemeModeChanged,
    this.arguments,
  });

  final String activity;
  final Object? arguments;
  final ValueListenable<ThemeMode> themeMode;
  final ValueChanged<ThemeMode> onThemeModeChanged;

  @override
  Widget build(BuildContext context) {
    void navigate(String target, {Object? arguments}) {
      final route = spaActivityPaths[target];
      if (route == null) return;
      if (target == 'ActivitySideNavigation') {
        // React ActivityHome replaces the current Activity for this entry.
        Navigator.of(context).pushReplacementNamed(route, arguments: arguments);
      } else {
        Navigator.of(context).pushNamed(route, arguments: arguments);
      }
    }

    void goHome() {
      Navigator.of(context).pushNamed('/');
    }

    void goBack() => Navigator.of(context).maybePop();

    if (activity == 'ActivityHome') {
      return _SpaHomePage(
        navigate: navigate,
        themeMode: themeMode,
        onThemeModeChanged: onThemeModeChanged,
        depth: Navigator.of(context).widget.observers
            .whereType<SpaGestureObserver>()
            .first
            .activityIndex,
      );
    }

    if (activity == 'ActivityDemoHome') {
      return SpaDemoHomePage(navigate: navigate);
    }

    if (activity == 'ActivityDemoArticleDetail') {
      return SpaArticleDetailPage(
        articleId: arguments is int ? arguments as int : null,
        goBack: goBack,
      );
    }

    if (activity == 'ActivityNotFound') {
      return Scaffold(
        backgroundColor: context.seedColor.bg.layerDefault,
        appBar: SeedTopNavigation(
          title: spaHasEmptyAppBarLeft(context)
              ? spaRootTitle(context, 'Error')
              : null,
          titleText: spaHasEmptyAppBarLeft(context) ? null : 'Error',
          actions: [
            SeedTopNavigationIconButton(
              icon: const Icon(Icons.home_outlined),
              semanticsLabel: 'Home',
              onPressed: goHome,
            ),
          ],
        ),
        body: const SafeArea(top: false, child: Text('404 Not Found')),
      );
    }

    final Widget? body =
        buildReact33Page(activity, navigate: navigate, goBack: goBack) ??
        buildFormsPage(
          activity,
          context,
          navigate: navigate,
          goBack: goBack,
          arguments: arguments,
        ) ??
        buildNavigationPage(
          activity,
          context,
          navigate: navigate,
          goBack: goBack,
          arguments: arguments,
        ) ??
        buildOverlayPage(
          activity,
          context,
          navigate: navigate,
          goBack: goBack,
          arguments: arguments,
        ) ??
        buildDisplayPage(
          activity,
          context,
          navigate: navigate,
          goBack: goBack,
          arguments: arguments,
        ) ??
        buildScreenPage(
          activity,
          context,
          navigate: navigate,
          goBack: goBack,
          arguments: arguments,
        ) ??
        buildExtraPage(
          activity,
          context,
          navigate: navigate,
          goBack: goBack,
          arguments: arguments,
        ) ??
        buildFlutterExamplePage(activity, navigate: navigate) ??
        buildIacvtPage(activity) ??
        buildRenderingExample(activity) ??
        buildDiagnosticPage(activity);

    if (body is SpaOwnScaffold) return body;
    if (activity == 'ActivitySideNavigation') {
      // No AppBar here. Side insets are applied here; the page itself lets
      // the side navigation surface bleed under the status bar and insets
      // only its content (see _withStatusBarBleed).
      return Scaffold(
        backgroundColor: context.seedColor.bg.layerDefault,
        body: body == null
            ? null
            : SafeArea(top: false, bottom: false, child: body),
      );
    }

    final titleString = activity == 'ActivityDetail' && arguments is Map
        ? ((arguments as Map)['title'] as String? ?? '')
        : activity == 'ActivityDetail'
        ? ''
        : activity == 'ActivityTransitionStyle'
        ? (arguments is Map
                  ? (arguments as Map)['transitionStyle'] as String?
                  : null) ??
              'Transition Styles'
        : activity == 'ActivityMannerTempLevel'
        ? 'MannerTempLevel'
        : activity == 'ActivityPluginBasicUI'
        ? 'Random Long Title Hello World'
        : activity == 'ActivityAvatarStack'
        ? 'Avatar'
        : activity == 'ActivityTimePicker'
        ? 'TimePicker'
        : activity == 'ActivityTabsAutoHeightLazy'
        ? 'Tabs AutoHeight + LazyMount'
        : activity == 'ActivityChipTabsScrollFog'
        ? 'ChipTabs ScrollFog + LazyMount'
        : activity == 'ActivityAlertDialogActivity' ||
              activity == 'ActivityBottomSheetActivity'
        ? 'Activity'
        : activity == 'ActivitySidePanelActivity'
        ? 'Side Panel Activity'
        : activity == 'ActivityForm'
        ? 'Form Components'
        : activity == 'ActivityPartialDarkMode'
        ? 'Partial Dark Mode'
        : spaActivityTitle(activity);
    final centered = activity == 'ActivitySwipeBackKeyboard';
    final insetTitle =
        !centered &&
        activity != 'ActivityPluginBasicUI' &&
        !_activitiesWithoutAppBarLeft.contains(activity) &&
        spaHasEmptyAppBarLeft(context);
    // @stackflow/plugin-basic-ui has its own light surface in every mode.
    final lightSurface = activity == 'ActivityPluginBasicUI';
    final bar = SeedTopNavigation(
      title: insetTitle
          ? spaRootTitle(
              context,
              titleString,
              color: lightSurface
                  ? SeedThemeData.light().colorScheme.fg.neutral
                  : null,
            )
          : null,
      titleText: insetTitle ? null : titleString,
      centerTitle: centered ? true : null,
      actions: [
        if (activity == 'ActivityPartialDarkMode')
          for (var i = 0; i < 2; i++)
            SeedTopNavigationIconButton(
              icon: const Icon(Icons.notifications_none),
              semanticsLabel: 'Notification ${i + 1}',
              onPressed: () {},
            ),
        if (!_activitiesWithoutHomeAction.contains(activity))
          SeedTopNavigationIconButton(
            icon: Icon(lightSurface ? Icons.home_rounded : Icons.home_outlined),
            // Official AppBarIconButton aria-label: "Home" everywhere except
            // ActivityScaleFeedback.tsx, which uses "홈".
            semanticsLabel: activity == 'ActivityScaleFeedback' ? '홈' : 'Home',
            onPressed: goHome,
          ),
      ],
    );
    // The official basicUIPlugin({theme}) uses an independent AppBar recipe:
    // 2.75rem/44px on iOS, 3.5rem/56px on Android. SeedTopNavigation is a
    // distinct SEED AppBar recipe with a fixed 56px public contract, so only
    // this plugin activity uses a route-local 44px toolbar on iOS.
    // Theme.platform already follows the official UA rule on the web.
    final pluginCupertino =
        lightSurface && Theme.of(context).platform == TargetPlatform.iOS;
    final PreferredSizeWidget effectiveBar = pluginCupertino
        ? AppBar(
            toolbarHeight: 44,
            backgroundColor: Colors.white,
            foregroundColor: const Color(0xFF212124),
            surfaceTintColor: Colors.transparent,
            elevation: 0,
            scrolledUnderElevation: 0,
            centerTitle: true,
            titleSpacing: 0,
            automaticallyImplyLeading: false,
            title: const Text(
              'Random Long Title Hello World',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: Color(0xFF212124),
              ),
            ),
            // basicUIPlugin's renderBackButton() returns null for isRoot.
            leading: ModalRoute.of(context)?.isFirst == false
                ? IconButton(
                    tooltip: 'Back',
                    icon: const Icon(Icons.chevron_left_rounded),
                    onPressed: goBack,
                  )
                : null,
            actions: [
              IconButton(
                tooltip: 'Home',
                icon: const Icon(Icons.home_rounded),
                onPressed: goHome,
              ),
            ],
          )
        : bar;
    final actualBody =
        body ??
        SeedResultSection(
          asset: const Icon(Icons.search_off_rounded, size: 44),
          title: '구현되지 않은 예제입니다.',
          description: '해당 Activity의 Flutter 화면이 아직 구현되지 않았습니다.',
          primaryActionLabel: '홈으로',
          onPrimaryAction: goHome,
        );
    final insetBody = switch (activity) {
      'ActivityTextAndLoading' => Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: actualBody,
        ),
      ),
      _ => actualBody,
    };
    final swipeBar =
        !lightSurface && Theme.of(context).platform == TargetPlatform.iOS;
    final screen = spaActivityScaffold(
      backgroundColor: swipeBar
          ? Colors.transparent
          : lightSurface
          ? Colors.white
          : null,
      appBar: PreferredSize(
        preferredSize: effectiveBar.preferredSize,
        child: lightSurface && !pluginCupertino
            ? SeedTheme(
                data: SeedThemeData.light(
                  fontFamily: context.seedTypography.t5Regular.fontFamily,
                ),
                child: AnnotatedRegion<SystemUiOverlayStyle>(
                  value: const SystemUiOverlayStyle(
                    statusBarIconBrightness: Brightness.dark,
                    statusBarBrightness: Brightness.light,
                  ),
                  child: effectiveBar,
                ),
              )
            : swipeBar
            ? spaSwipeBar(context, bar)
            : effectiveBar,
      ),
      body: Material(
        type: MaterialType.transparency,
        child:
            (activity == 'ActivitySafeAreaBleed' ||
                activity == 'ActivityTransparentBar')
            // These two recipes intentionally render a full-bleed
            // background and apply their own inset to foreground text.
            ? actualBody
            : SafeArea(
                left: true,
                right: true,
                top: false,
                bottom: false,
                child: insetBody,
              ),
      ),
    );
    if (!swipeBar) return screen;
    // Keep the body opaque while both activity titles share the bar area.
    return Stack(
      fit: StackFit.expand,
      children: [
        Positioned.fill(
          top: MediaQuery.paddingOf(context).top + bar.preferredSize.height,
          child: ColoredBox(color: Theme.of(context).scaffoldBackgroundColor),
        ),
        screen,
      ],
    );
  }
}

class _SpaHomePage extends StatefulWidget {
  const _SpaHomePage({
    required this.navigate,
    required this.themeMode,
    required this.onThemeModeChanged,
    required this.depth,
  });

  final SpaNavigate navigate;
  final ValueListenable<ThemeMode> themeMode;
  final ValueChanged<ThemeMode> onThemeModeChanged;
  final int depth;

  @override
  State<_SpaHomePage> createState() => _SpaHomePageState();
}

// The CSS grid stretches each cell to the tallest card in its row. Wrap does
// not, so geometry is grouped into rows before emulating per-cell CSS sticky.
class _SpaSectionBounds {
  const _SpaSectionBounds({
    required this.index,
    required this.top,
    required this.bottom,
    required this.left,
    required this.width,
    required this.titleTop,
    required this.titleHeight,
  });
  final int index;
  final double top;
  final double bottom;
  final double left;
  final double width;
  final double titleTop;
  final double titleHeight;
}

class _SpaPinnedHeading {
  const _SpaPinnedHeading(this.index, this.left, this.width, this.top);
  final int index;
  final double left;
  final double width;
  final double top;
}

// React ActivityHome.tsx:599-622 attaches a rounded-top mask to each sticky
// title. Only the two outside corner wedges are opaque; the center stays
// transparent so the scrolled card content is not covered by a 14px strip.
class _SpaStickyCornerWedgesPainter extends CustomPainter {
  const _SpaStickyCornerWedgesPainter(this.background);
  final Color background;

  @override
  void paint(Canvas canvas, Size size) {
    final radius = math.min(SeedDimension.x3_5, size.width / 2);
    if (radius <= 0) return;
    final paint = Paint()..color = background;
    final left = Path()
      ..moveTo(0, 0)
      ..lineTo(radius, 0)
      ..arcTo(
        Rect.fromCircle(center: Offset(radius, radius), radius: radius),
        -math.pi / 2,
        -math.pi / 2,
        false,
      )
      ..close();
    final right = Path()
      ..moveTo(size.width - radius, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width, radius)
      ..arcTo(
        Rect.fromCircle(
          center: Offset(size.width - radius, radius),
          radius: radius,
        ),
        0,
        -math.pi / 2,
        false,
      )
      ..close();
    canvas.drawPath(left, paint);
    canvas.drawPath(right, paint);
  }

  @override
  bool shouldRepaint(covariant _SpaStickyCornerWedgesPainter oldDelegate) =>
      oldDelegate.background != background;
}

class _SpaHomePageState extends State<_SpaHomePage>
    with AlertDialogStep<_SpaHomePage> {
  final ScrollController _scroll = ScrollController();
  final ScrollController _chipScroll = ScrollController();
  Drag? _pinnedHeadingDrag;
  final GlobalKey _viewportKey = GlobalKey();
  final GlobalKey _chipRowKey = GlobalKey();
  final List<GlobalKey> _chipKeys = List.generate(
    spaSections.length,
    (_) => GlobalKey(),
  );
  final List<GlobalKey> _sectionKeys = List.generate(
    spaSections.length,
    (_) => GlobalKey(),
  );
  final List<GlobalKey> _titleKeys = List.generate(
    spaSections.length,
    (_) => GlobalKey(),
  );
  int _selectedSection = 0;
  final _chipNodes = List.generate(spaSections.length, (_) => FocusNode());
  int _jumpId = 0;
  double? _jumpOffset;
  bool _isJumping = false;
  bool _layoutMeasureQueued = false;
  double _stripHeight = 52;
  // CSS Grid's default align-items:stretch makes every cell in a row as tall
  // as its tallest sibling. Wrap computes row height but does not stretch its
  // children; preserve each section's natural height for sticky measurement
  // and give the cell an independently measured row minimum height.
  List<double> _gridRowMinHeights = const [];
  List<_SpaPinnedHeading> _pinnedHeadings = const [];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _updateSelectedSection();
    });
    // Offset listeners run before layout, when sections report old positions.
    _scroll.addListener(
      () => WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _updateSelectedSection();
      }),
    );
  }

  @override
  void dispose() {
    _pinnedHeadingDrag?.cancel();
    _scroll.dispose();
    _chipScroll.dispose();
    for (final node in _chipNodes) {
      node.dispose();
    }
    super.dispose();
  }

  // A descendant may change its intrinsic size without rebuilding Home (for
  // example when an async font or the inherited text scaler relayouts a chip
  // or section). React observes the strip with ResizeObserver; Flutter's
  // equivalent must listen to *layout notifications*, not only build/scroll.
  void _scheduleLayoutMeasure() {
    if (!mounted || _layoutMeasureQueued) return;
    _layoutMeasureQueued = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _layoutMeasureQueued = false;
      if (mounted) _updateSelectedSection();
    });
    // SizeChangedLayoutNotifier dispatches at the end of a frame. Ensure its
    // follow-up measurement receives a frame even with no parent rebuild.
    WidgetsBinding.instance.scheduleFrame();
  }

  void _revealChip(int index) {
    if (!_chipScroll.hasClients) return;
    final render = _chipKeys[index].currentContext?.findRenderObject();
    if (render == null || !render.attached) return;
    final viewport = RenderAbstractViewport.of(render);
    // ChipTabs includes the list gutter in the visibility check. The viewport
    // already sits inside AppScreen's safe area and resolves the axis direction.
    const margin = SeedDimension.x4;
    final leading = viewport.getOffsetToReveal(render, 0).offset - margin;
    final trailing = viewport.getOffsetToReveal(render, 1).offset + margin;
    final position = _chipScroll.position;
    var target = position.pixels;
    if (target > leading) {
      target = leading;
    } else if (target < trailing) {
      target = trailing;
    }
    target = target.clamp(position.minScrollExtent, position.maxScrollExtent);
    if ((target - position.pixels).abs() <= 0.5) {
      // A quick reversal can leave an earlier reveal still moving away.
      if (position.isScrollingNotifier.value) position.jumpTo(position.pixels);
      return;
    }
    _chipScroll.animateTo(
      target,
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeInOut,
    );
    // DrivenScrollActivity normally absorbs the next tap to stop scrolling.
    // The pinned tabs must keep accepting selections during either animation.
    position.context.setIgnorePointer(false);
  }

  // React renders each sticky HStack *inside* AppScreenContent. A tap on the
  // heading must not activate a list item scrolling underneath it, but a
  // gesture starting on that same heading must still scroll the page. Share
  // ScrollPosition's drag/ballistic physics instead of implementing an offset
  // or velocity approximation for the overlaid Flutter heading.
  void _startPinnedHeadingDrag(DragStartDetails details) {
    if (!_scroll.hasClients) return;
    _pinnedHeadingDrag?.cancel();
    _pinnedHeadingDrag = _scroll.position.drag(details, () {
      _pinnedHeadingDrag = null;
    });
  }

  void _updatePinnedHeadingDrag(DragUpdateDetails details) =>
      _pinnedHeadingDrag?.update(details);

  void _endPinnedHeadingDrag(DragEndDetails details) {
    final drag = _pinnedHeadingDrag;
    _pinnedHeadingDrag = null;
    drag?.end(details);
  }

  void _cancelPinnedHeadingDrag() {
    final drag = _pinnedHeadingDrag;
    _pinnedHeadingDrag = null;
    drag?.cancel();
  }

  void _updateSelectedSection() {
    final rowRender = _chipRowKey.currentContext?.findRenderObject();
    if (rowRender is RenderBox && rowRender.attached) {
      // A horizontal viewport doesn't constrain its child on the main axis.
      // Observe the intrinsic row height rather than the clipped sliver.
      final measured = math.max(52.0, rowRender.size.height + 16);
      if ((_stripHeight - measured).abs() > 0.5) {
        setState(() => _stripHeight = measured);
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _updateSelectedSection();
        });
        return;
      }
    }

    final viewport = _viewportKey.currentContext?.findRenderObject();
    if (viewport is! RenderBox || !viewport.attached) return;
    final origin = viewport.localToGlobal(Offset.zero);
    final rows = <List<_SpaSectionBounds>>[];
    for (var i = 0; i < _sectionKeys.length; i++) {
      final render = _sectionKeys[i].currentContext?.findRenderObject();
      final title = _titleKeys[i].currentContext?.findRenderObject();
      if (render is! RenderBox ||
          !render.attached ||
          title is! RenderBox ||
          !title.attached) {
        continue;
      }
      final sectionOffset = render.localToGlobal(Offset.zero) - origin;
      final titleOffset = title.localToGlobal(Offset.zero) - origin;
      final section = _SpaSectionBounds(
        index: i,
        top: sectionOffset.dy,
        bottom: sectionOffset.dy + render.size.height,
        left: sectionOffset.dx,
        width: render.size.width,
        titleTop: titleOffset.dy,
        titleHeight: title.size.height,
      );
      if (rows.isEmpty || (rows.last.first.top - section.top).abs() > 1) {
        rows.add([section]);
      } else {
        rows.last.add(section);
      }
    }

    final measuredRowHeights = <double>[
      for (final row in rows)
        row.map((section) => section.bottom - section.top).reduce(math.max),
    ];
    final rowHeightsChanged =
        measuredRowHeights.length != _gridRowMinHeights.length ||
        List.generate(measuredRowHeights.length, (i) => i).any(
          (i) =>
              i >= _gridRowMinHeights.length ||
              (measuredRowHeights[i] - _gridRowMinHeights[i]).abs() > 0.5,
        );

    final headings = <_SpaPinnedHeading>[];
    // Several tabs can share a grid row or the same clamped bottom offset.
    // Keep the explicit choice until the page actually scrolls again.
    if (!_isJumping && _scroll.offset != _jumpOffset) _jumpOffset = null;
    final trackScroll = !_isJumping && _jumpOffset == null;
    var selected = _selectedSection;
    var latestRowTop = double.negativeInfinity;
    final stickyTop = _stripHeight + 8;
    // IntersectionObserver(rootMargin: "0px 0px -80% 0px") in React:
    // only sections intersecting the scrollport's first 20% participate.
    final observationBottom = viewport.size.height * 0.2;
    for (final row in rows) {
      final rowTop = row.first.top;
      final rowBottom = row.map((section) => section.bottom).reduce(math.max);
      if (trackScroll &&
          rowTop < observationBottom &&
          rowBottom > 0 &&
          rowTop > latestRowTop) {
        selected = row.first.index; // First column in latest visible row.
        latestRowTop = rowTop;
      }
      if (rowTop > stickyTop || rowBottom <= 0) continue;
      for (final section in row) {
        if (section.titleTop >= stickyTop - 0.5) continue;
        final pinnedTop = math.min(stickyTop, rowBottom - section.titleHeight);
        if (pinnedTop + section.titleHeight <= _stripHeight) continue;
        headings.add(
          _SpaPinnedHeading(
            section.index,
            section.left,
            section.width,
            pinnedTop,
          ),
        );
      }
    }

    final sameHeadings =
        _pinnedHeadings.length == headings.length &&
        List.generate(headings.length, (i) => i).every((i) {
          final before = _pinnedHeadings[i];
          final after = headings[i];
          return before.index == after.index &&
              (before.left - after.left).abs() < 0.5 &&
              (before.width - after.width).abs() < 0.5 &&
              (before.top - after.top).abs() < 0.5;
        });
    final selectionChanged = selected != _selectedSection;
    if ((!sameHeadings || selectionChanged || rowHeightsChanged) && mounted) {
      setState(() {
        if (rowHeightsChanged) _gridRowMinHeights = measuredRowHeights;
        _selectedSection = selected;
        _pinnedHeadings = headings;
      });
      if (selectionChanged) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && selected == _selectedSection) _revealChip(selected);
        });
      }
    }
  }

  Future<void> _jumpTo(int index) async {
    final render = _sectionKeys[index].currentContext?.findRenderObject();
    if (render is! RenderBox || !_scroll.hasClients) return;
    final viewport = _viewportKey.currentContext?.findRenderObject();
    if (viewport is! RenderBox || !viewport.attached) return;
    final jumpId = ++_jumpId;
    setState(() {
      _isJumping = true;
      _selectedSection = index;
    });
    _revealChip(index);
    final top = render.localToGlobal(Offset.zero).dy;
    final viewportTop = viewport.localToGlobal(Offset.zero).dy;
    final offset = (_scroll.offset + top - viewportTop - _stripHeight - 8)
        .clamp(0.0, _scroll.position.maxScrollExtent);
    final jump = _scroll.animateTo(
      offset,
      duration: const Duration(milliseconds: 320),
      curve: Curves.easeInOutCubic,
    );
    _scroll.position.context.setIgnorePointer(false);
    await jump;
    if (mounted && jumpId == _jumpId) {
      _jumpOffset = offset;
      _isJumping = false;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _updateSelectedSection();
      });
    }
  }

  void _handleEntry(SpaEntry entry) {
    if (entry.activity == 'HomeAlertDialogStep') {
      openAlertDialogStep();
    } else if (entry.activity.startsWith('Snackbar')) {
      if (entry.activity == 'SnackbarWorkaround') {
        final controller = SeedSnackbarProvider.of(context);
        controller.close();
        Future<void>.delayed(Duration.zero, () {
          if (mounted) {
            controller.show(
              child: const SeedSnackbar(message: 'Workaround Snackbar'),
            );
          }
        });
        return;
      }
      final variant = switch (entry.activity) {
        'SnackbarPositive' => SeedSnackbarVariant.positive,
        'SnackbarCritical' => SeedSnackbarVariant.critical,
        _ => SeedSnackbarVariant.neutral,
      };
      final queued = entry.activity == 'SnackbarQueued';
      SeedSnackbarProvider.of(context).show(
        strategy: queued
            ? SeedSnackbarStrategy.queued
            : SeedSnackbarStrategy.immediate,
        child: SeedSnackbar(
          message: queued ? 'Queued Snackbar' : 'Disco Party!',
          actionLabel: queued ? null : 'Dance',
          onAction: queued ? null : () {},
          variant: variant,
        ),
      );
    } else {
      widget.navigate(entry.activity, arguments: entry.arguments);
    }
  }

  Widget _listMenu(SpaEntry entry) => SeedMenuTrigger(
    matchReferenceWidth: true,
    triggerBuilder: (_, open, toggle) =>
        SeedListItem(titleText: entry.title, showDivider: false, onTap: toggle),
    builder: (_) => SeedMenu(
      semanticsLabel: entry.title,
      groups: [
        SeedMenuGroupData(
          items: [
            SeedMenuItemData(
              label: '추가',
              prefixIcon: const Icon(Icons.add),
              onTap: () {},
            ),
            SeedMenuItemData(
              label: '수정',
              prefixIcon: const Icon(Icons.edit_outlined),
              onTap: () {},
            ),
          ],
        ),
        SeedMenuGroupData(
          items: [
            SeedMenuItemData(
              label: '삭제',
              prefixIcon: const Icon(Icons.delete_outline),
              isDestructive: true,
              onTap: () {},
            ),
          ],
        ),
      ],
    ),
  );

  // The sliver already reserves the pinned chip strip. The heading and
  // corner caps, painted over the grid, are outside that scroll geometry.
  double get _gridFocusInset {
    var height = 0.0;
    for (final key in _titleKeys) {
      final title = key.currentContext?.findRenderObject();
      if (title is RenderBox && title.hasSize) {
        height = math.max(height, title.size.height);
      }
    }
    return 8 + height + SeedDimension.x3_5;
  }

  Widget _sectionHeading(int index, {required bool pinned}) {
    final section = spaSections[index];
    final colors = context.seedColor;
    // A sticky CSS heading is one element. Keep the measured copy laid out,
    // but expose only the heading that is visible at the top of this column.
    return ExcludeSemantics(
      excluding: !pinned && _pinnedHeadings.any((h) => h.index == index),
      child: Semantics(
        header: true,
        headingLevel: 2,
        child: Padding(
          key: pinned
              ? ValueKey('spa-pinned-section-title-$index')
              : _titleKeys[index],
          padding: const EdgeInsets.fromLTRB(4, 4, 4, 8),
          child: Row(
            children: [
              Icon(section.icon, size: 20, color: colors.fg.neutralSubtle),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  section.title,
                  style: context.seedTypography.t5Medium,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _entryButton(SpaEntry entry) {
    final dialog =
        entry.activity == 'ActivityMenuSheet' ||
        entry.activity == 'ActivitySwipeableMenuSheet';
    return SeedListItem(
      title: dialog
          ? Builder(
              builder: (context) {
                final expanded = SpaHistoryDelegate.of(context)
                    .isPresentedFrom(context, entry.activity);
                return Semantics(
                  expanded: expanded,
                  hint: expanded ? null : '대화상자 열기',
                  child: Text(entry.title),
                );
              },
            )
          : null,
      titleText: dialog
          ? null
          : entry.activity == 'ActivityHome'
          ? '홈 다시 push (깊이: ${widget.depth})'
          : entry.title,
      detailText:
          entry.activity.startsWith('Snackbar') ||
              entry.activity == 'HomeAlertDialogStep'
          ? null
          : entry.activity,
      showDivider: false,
      onTap: () => _handleEntry(entry),
    );
  }

  // The sticky header is built during sliver layout. Give its selected
  // chip the first stop, then follow the catalog section by section even
  // when the grid uses multiple columns or rows move above the header.
  Widget _gridScrollView({required List<Widget> slivers}) =>
      FocusTraversalGroup(
        policy: OrderedTraversalPolicy(secondary: WidgetOrderTraversalPolicy()),
        child: CustomScrollView(controller: _scroll, slivers: slivers),
      );

  Widget _buildSection(SpaSection section, int index) {
    final colors = context.seedColor;
    return Column(
      key: _sectionKeys[index],
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        _sectionHeading(index, pinned: false),
        Semantics(
          role: SemanticsRole.list,
          container: true,
          explicitChildNodes: true,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: ColoredBox(
              color: colors.bg.layerDefault,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Column(
                  children: [
                    for (final entry in section.entries)
                      Semantics(
                        role: SemanticsRole.listItem,
                        container: true,
                        explicitChildNodes: true,
                        child: entry.activity == 'HomeListMenu'
                            ? _listMenu(entry)
                            : _entryButton(entry),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _pinnedHeading(_SpaPinnedHeading heading, SeedColorScheme colors) {
    return Positioned(
      left: heading.left,
      top: heading.top - _stripHeight - 8,
      width: heading.width,
      child: Listener(
        onPointerSignal: (event) {
          if (event is PointerScrollEvent && _scroll.hasClients) {
            _scroll.position.pointerScroll(event.scrollDelta.dy);
          }
        },
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          // The React title is inert; the tap recognizer only shields the
          // card beneath it and must not advertise a fake accessibility action.
          excludeFromSemantics: true,
          onTap: () {},
          onVerticalDragStart: _startPinnedHeadingDrag,
          onVerticalDragUpdate: _updatePinnedHeadingDrag,
          onVerticalDragEnd: _endPinnedHeadingDrag,
          onVerticalDragCancel: _cancelPinnedHeadingDrag,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ColoredBox(
                // Preserve the existing public test hook for the single-column title.
                key: _pinnedHeadings.length == 1
                    ? const ValueKey('spa-pinned-section-title')
                    : null,
                color: colors.bg.layerBasement,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Extend the sticky heading background through HEADER_GAP.
                    const SizedBox(height: 8),
                    _sectionHeading(heading.index, pinned: true),
                  ],
                ),
              ),
              SizedBox(
                width: heading.width,
                height: SeedDimension.x3_5,
                child: CustomPaint(
                  key: ValueKey('spa-pinned-cap-${heading.index}'),
                  painter: _SpaStickyCornerWedgesPainter(
                    colors.bg.layerBasement,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    bindAlertDialogStep(navigate: widget.navigate);
    final colors = context.seedColor;
    // The CSS AppScreen layer applies safe-area left/right before its grid.
    final horizontalSafe = MediaQuery.paddingOf(context);
    final viewportWidth = MediaQuery.sizeOf(context).width;
    final width = viewportWidth - horizontalSafe.left - horizontalSafe.right;
    // CSS media-query breakpoints use the viewport width, not the width
    // remaining after the app-screen layer's horizontal safe-area padding.
    final columns = viewportWidth >= 1440
        ? 4
        : viewportWidth >= 1280
        ? 3
        : viewportWidth >= 768
        ? 2
        : 1;
    // Android hands the first frame a 0x0 view; keep the card width valid.
    final available = math.max(0.0, width - 32 - (columns - 1) * 20);
    final cardWidth = available / columns;
    // A media-query text-scale or viewport change may relayout the chip row
    // without emitting a scroll event. Re-measure after that layout.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _updateSelectedSection();
    });

    return spaCupertinoScaffold(
      context,
      background: colors.bg.layerBasement,
      bar: SeedTopNavigation(
        titleText: 'Home',
        backgroundColor: colors.bg.layerBasement,
        leading: !spaIsRootRoute(context)
            ? SeedTopNavigationIconButton(
                icon: const Icon(Icons.chevron_left_rounded),
                semanticsLabel: '뒤로',
                onPressed: () => Navigator.of(context).maybePop(),
              )
            : null,
        actions: [
          Tooltip(
            message: flutterExamplesTitle,
            excludeFromSemantics: true,
            child: SeedTopNavigationIconButton(
              icon: const Icon(Icons.widgets_outlined),
              semanticsLabel: flutterExamplesTitle,
              onPressed: () => widget.navigate('ActivityFlutterExamples'),
            ),
          ),
          ValueListenableBuilder<ThemeMode>(
            valueListenable: widget.themeMode,
            builder: (context, selectedMode, _) => SeedMenuTrigger(
              align: SeedOverlayAlign.end,
              triggerBuilder: (context, open, toggle) =>
                  SeedTopNavigationIconButton(
                    icon: Icon(switch (selectedMode) {
                      ThemeMode.system => Icons.brightness_auto_outlined,
                      ThemeMode.light => Icons.light_mode_outlined,
                      ThemeMode.dark => Icons.dark_mode_outlined,
                    }),
                    semanticsLabel: switch (selectedMode) {
                      ThemeMode.system => '테마 설정: 자동',
                      ThemeMode.light => '테마 설정: 라이트',
                      ThemeMode.dark => '테마 설정: 다크',
                    },
                    onPressed: toggle,
                  ),
              builder: (context) => SeedMenu(
                groups: [
                  SeedMenuGroupData(
                    items: [
                      for (final (mode, label, icon) in [
                        (
                          ThemeMode.system,
                          '자동',
                          Icons.brightness_auto_outlined,
                        ),
                        (ThemeMode.light, '라이트', Icons.light_mode_outlined),
                        (ThemeMode.dark, '다크', Icons.dark_mode_outlined),
                      ])
                        SeedMenuItemData(
                          label: label,
                          prefixIcon: Icon(icon),
                          suffixIcon: selectedMode == mode
                              ? const Icon(Icons.check_rounded)
                              : null,
                          onTap: () => widget.onThemeModeChanged(mode),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          SeedTopNavigationIconButton(
            icon: const Icon(Icons.notifications_none_rounded),
            semanticsLabel: '알림',
            onPressed: () {},
          ),
        ],
      ),
      body: SafeArea(
        left: true,
        right: true,
        top: false,
        bottom: false,
        child: Stack(
          key: _viewportKey,
          children: [
            SeedPullToRefresh(
              onRefresh: () async =>
                  Future<void>.delayed(const Duration(milliseconds: 1000)),
              child: _gridScrollView(
                slivers: [
                  SliverPersistentHeader(
                    pinned: true,
                    delegate: _SpaChipBarDelegate(
                      background: colors.bg.layerBasement,
                      index: _selectedSection,
                      onSelect: _jumpTo,
                      scrollController: _chipScroll,
                      chipKeys: _chipKeys,
                      nodes: _chipNodes,
                      chipRowKey: _chipRowKey,
                      extent: _stripHeight,
                      onRowResized: _scheduleLayoutMeasure,
                    ),
                  ),
                  SliverPadding(
                    // ActivityHome Grid pb="x4" + AppScreen
                    // layerOffsetBottom="safeArea". Neither is a 24px
                    // fixed gutter: the additional area follows the device.
                    padding: EdgeInsets.fromLTRB(
                      16,
                      8,
                      16,
                      16 + MediaQuery.paddingOf(context).bottom,
                    ),
                    sliver: SliverToBoxAdapter(
                      child: Wrap(
                        spacing: 20,
                        runSpacing: 20,
                        children: [
                          for (var i = 0; i < spaSections.length; i++)
                            SizedBox(
                              width: cardWidth,
                              child: ConstrainedBox(
                                constraints: BoxConstraints(
                                  minHeight:
                                      i ~/ columns < _gridRowMinHeights.length
                                      ? _gridRowMinHeights[i ~/ columns]
                                      : 0,
                                ),
                                // The cell stretches to its CSS grid row's
                                // height without capping its natural content.
                                // Its section can freely grow or shrink when
                                // text scales or intrinsic labels change.
                                child:
                                    NotificationListener<
                                      SizeChangedLayoutNotification
                                    >(
                                      onNotification: (_) {
                                        _scheduleLayoutMeasure();
                                        return false;
                                      },
                                      child: Align(
                                        alignment: Alignment.topLeft,
                                        child: SizeChangedLayoutNotifier(
                                          child: _buildSection(
                                            spaSections[i],
                                            i,
                                          ),
                                        ),
                                      ),
                                    ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (_pinnedHeadings.isNotEmpty)
              Positioned.fill(
                child: Padding(
                  padding: EdgeInsets.only(top: _stripHeight),
                  child: ClipRect(
                    child: Stack(
                      children: [
                        for (final heading in _pinnedHeadings)
                          _pinnedHeading(heading, colors),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _SpaChipBarDelegate extends SliverPersistentHeaderDelegate {
  _SpaChipBarDelegate({
    required this.background,
    required this.index,
    required this.onSelect,
    required this.scrollController,
    required this.chipKeys,
    required this.nodes,
    required this.chipRowKey,
    required this.extent,
    required this.onRowResized,
  });
  final Color background;
  final int index;
  final ValueChanged<int> onSelect;
  final ScrollController scrollController;
  final List<GlobalKey> chipKeys;
  final List<FocusNode> nodes;
  final GlobalKey chipRowKey;
  final double extent;
  final VoidCallback onRowResized;

  void _activate(int target) {
    nodes[target].requestFocus();
    onSelect(target);
  }

  KeyEventResult _onKey(BuildContext context, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    if (!nodes.any((node) => node.hasPrimaryFocus)) {
      return KeyEventResult.ignored;
    }
    // Scrolling can change the selected section without moving keyboard focus.
    final current = index;
    final step = Directionality.of(context) == TextDirection.rtl ? -1 : 1;
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.arrowUp ||
        key == LogicalKeyboardKey.arrowDown) {
      return KeyEventResult.skipRemainingHandlers;
    }
    final target = switch (key) {
      LogicalKeyboardKey.arrowRight => (current + step) % nodes.length,
      LogicalKeyboardKey.arrowLeft => (current - step) % nodes.length,
      LogicalKeyboardKey.home => 0,
      LogicalKeyboardKey.end => nodes.length - 1,
      _ => null,
    };
    if (target == null) return KeyEventResult.ignored;
    _activate(target);
    return KeyEventResult.handled;
  }

  Widget _tab(int i) {
    final node = nodes[i]..skipTraversal = index != i;
    final title = spaSections[i].title;
    return ListenableBuilder(
      listenable: node,
      builder: (context, child) => Semantics(
        container: true,
        excludeSemantics: true,
        role: SemanticsRole.tab,
        label: title,
        selected: index == i,
        enabled: true,
        focusable: true,
        focused: node.hasPrimaryFocus,
        onFocus: node.requestFocus,
        onTap: () => _activate(i),
        child: child,
      ),
      child: SeedChip(
        key: chipKeys[i],
        focusNode: node,
        label: title,
        checked: index == i,
        activateOnEnter: true,
        onCheckedChange: (_) => onSelect(i),
      ),
    );
  }

  @override
  double get minExtent => extent;
  @override
  double get maxExtent => extent;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    return ColoredBox(
      color: background,
      child: NotificationListener<SizeChangedLayoutNotification>(
        onNotification: (_) {
          onRowResized();
          return false;
        },
        child: SeedScrollFogMask(
          // At either endpoint the matching 16px gutter takes the fade.
          size: 16,
          placement: const {
            SeedScrollFogPlacement.left,
            SeedScrollFogPlacement.right,
          },
          child: SingleChildScrollView(
            controller: scrollController,
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: SizeChangedLayoutNotifier(
              child: FocusTraversalOrder(
                order: const NumericFocusOrder(0),
                child: FocusTraversalGroup(
                  child: Focus(
                    canRequestFocus: false,
                    onKeyEvent: (_, event) => _onKey(context, event),
                    child: Semantics(
                      container: true,
                      role: SemanticsRole.tabBar,
                      explicitChildNodes: true,
                      child: Row(
                        key: chipRowKey,
                        children: [
                          for (var i = 0; i < spaSections.length; i++) ...[
                            if (i > 0) const SizedBox(width: 8),
                            _tab(i),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  bool shouldRebuild(covariant _SpaChipBarDelegate old) =>
      old.background != background ||
      old.index != index ||
      old.onSelect != onSelect ||
      old.scrollController != scrollController ||
      old.chipKeys != chipKeys ||
      old.chipRowKey != chipRowKey ||
      old.extent != extent;
}
