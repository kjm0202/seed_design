import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:seed_design/seed_design.dart';
import 'package:seed_design_example/stackflow_spa/spa_routes.dart';
import 'package:seed_design_example/stackflow_spa/stackflow_spa.dart';

class _BrowserCursorModel {
  final entries = <Map<dynamic, dynamic>>[];
  int cursor = -1;
  int browserBackCalls = 0;
  int replacements = 0;

  Future<void> onRouteUpdate(MethodCall call) async {
    if (call.method != 'routeInformationUpdated') return;
    final entry = Map<dynamic, dynamic>.from(call.arguments as Map);
    if (entry['replace'] == true && cursor >= 0) {
      entries[cursor] = entry;
      replacements++;
    } else {
      entries.removeRange(cursor + 1, entries.length);
      entries.add(entry);
      cursor++;
    }
  }

  void back() {
    browserBackCalls++;
    if (cursor > 0) cursor--;
  }

  Future<void> visit(WidgetTester tester, int index) async {
    cursor = index;
    final entry = entries[index];
    final done = Completer<void>();
    tester.binding.defaultBinaryMessenger.handlePlatformMessage(
      SystemChannels.navigation.name,
      SystemChannels.navigation.codec.encodeMethodCall(
        MethodCall('pushRouteInformation', {
          'location': entry['uri'],
          'state': entry['state'],
        }),
      ),
      (_) => done.complete(),
    );
    await tester.pump();
    await done.future;
    await tester.pumpAndSettle();
  }
}

Future<_BrowserCursorModel> _start(WidgetTester tester, double width) async {
  tester.view.physicalSize = Size(width, 960);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final browser = _BrowserCursorModel();
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
    SystemChannels.navigation,
    browser.onRouteUpdate,
  );
  addTearDown(
    () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.navigation,
      null,
    ),
  );
  await tester.pumpWidget(StackflowSpaApp(onBrowserBack: browser.back));
  await tester.pumpAndSettle();
  return browser;
}

Future<void> browserVisit(
  WidgetTester tester,
  Map<dynamic, dynamic> entry,
) async {
  final done = Completer<void>();
  // The platform message emitted by Flutter Web for popstate.
  tester.binding.defaultBinaryMessenger.handlePlatformMessage(
    SystemChannels.navigation.name,
    SystemChannels.navigation.codec.encodeMethodCall(
      MethodCall('pushRouteInformation', {
        'location': entry['uri'],
        'state': entry['state'],
      }),
    ),
    (_) => done.complete(),
  );
  await tester.pump();
  await done.future;
  await tester.pumpAndSettle();
}

Future<NavigatorState> _startAtRoute(
  WidgetTester tester,
  String path, {
  String? userAgent,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(840, 660);
  tester.platformDispatcher.defaultRouteNameTestValue = path;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearDefaultRouteNameTestValue);
  await tester.pumpWidget(
    StackflowSpaApp(debugBrowserUserAgentOverride: userAgent),
  );
  await tester.pumpAndSettle();
  return tester.state<NavigatorState>(find.byType(Navigator));
}

void main() {
  testWidgets('browser history restores different single-root Activities', (
    tester,
  ) async {
    tester.platformDispatcher.defaultRouteNameTestValue = '/accordion';
    addTearDown(tester.platformDispatcher.clearDefaultRouteNameTestValue);
    final browser = await _start(tester, 390);
    final navigator = tester.state<NavigatorState>(find.byType(Navigator));
    final accordionIndex = browser.cursor;
    final accordionEntry = browser.entries[accordionIndex];
    final accordionState = accordionEntry['state'] as Map;
    expect(accordionEntry['uri'], '/accordion');
    expect(accordionState['seedActivities'], hasLength(1));
    expect(accordionState['seedActivityStateIds'], [isA<int>()]);
    expect(find.text('Accordion'), findsOneWidget);
    expect(navigator.canPop(), isFalse);

    // An address visit has no SPA metadata and replaces the Activity root.
    final tabsIndex = accordionIndex + 1;
    browser.entries.add({'uri': '/animated-tabs', 'state': null});
    await browser.visit(tester, tabsIndex);
    final tabsEntry = browser.entries[tabsIndex];
    final tabsState = tabsEntry['state'] as Map;
    expect(find.text('Animated Tabs'), findsOneWidget);
    expect(navigator.canPop(), isFalse);
    expect(tabsState['seedSessionId'], accordionState['seedSessionId']);
    expect(tabsState['seedActivities'], hasLength(1));
    expect(tabsState['seedActivityStateIds'], [isA<int>()]);

    await browser.visit(tester, accordionIndex);
    expect(find.text('Accordion'), findsOneWidget);
    expect(browser.entries[browser.cursor]['uri'], '/accordion');
    expect(navigator.canPop(), isFalse);

    await browser.visit(tester, tabsIndex);
    expect(find.text('Animated Tabs'), findsOneWidget);
    expect(browser.entries[browser.cursor]['uri'], '/animated-tabs');
    expect(navigator.canPop(), isFalse);
    expect(browser.entries, hasLength(2));
    expect(browser.browserBackCalls, 0);
    expect(tester.takeException(), isNull);
  });

  testWidgets('browser Back plays the top route exit transition', (
    tester,
  ) async {
    final browser = await _start(tester, 390);
    final homeIndex = browser.cursor;
    tester
        .state<NavigatorState>(find.byType(Navigator))
        .pushNamed('/animated-tabs');
    await tester.pumpAndSettle();
    final entry = browser.entries[homeIndex];
    browser.cursor = homeIndex;
    final done = Completer<void>();
    tester.binding.defaultBinaryMessenger.handlePlatformMessage(
      SystemChannels.navigation.name,
      SystemChannels.navigation.codec.encodeMethodCall(
        MethodCall('pushRouteInformation', {
          'location': entry['uri'],
          'state': entry['state'],
        }),
      ),
      (_) => done.complete(),
    );
    await tester.pump();
    await done.future;
    await tester.pump(const Duration(milliseconds: 60));
    // Both Activities stay painted while the top one leaves.
    expect(find.byType(SeedTopNavigation), findsNWidgets(2));
    await tester.pumpAndSettle();
    expect(find.byType(SeedTopNavigation), findsOneWidget);
    expect(find.text('Home'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  for (final width in [390.0, 800.0]) {
    testWidgets(
      'session PUSH POP invokes browser Back and preserves Forward at $width',
      (tester) async {
        final browser = await _start(tester, width);
        final homeIndex = browser.cursor;
        final navigator = tester.state<NavigatorState>(find.byType(Navigator));
        navigator.pushNamed('/animated-tabs');
        await tester.pumpAndSettle();
        final childIndex = browser.cursor;
        expect(childIndex, homeIndex + 1);
        expect(browser.entries[childIndex]['uri'], '/animated-tabs');
        navigator.pop();
        await tester.pumpAndSettle();
        expect(browser.browserBackCalls, 1);
        expect(browser.cursor, homeIndex);
        expect(browser.entries[childIndex]['uri'], '/animated-tabs');
        await browser.visit(tester, homeIndex);
        expect(find.text('Home'), findsOneWidget);
        await browser.visit(tester, childIndex);
        expect(find.text('Animated Tabs'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'nested POP preserves child and retained parent Back at $width',
      (tester) async {
        final browser = await _start(tester, width);
        final nav = tester.state<NavigatorState>(find.byType(Navigator));
        final homeIndex = browser.cursor;
        nav.pushNamed('/tabs');
        await tester.pumpAndSettle();
        final parentIndex = browser.cursor;
        nav.pushNamed('/animated-tabs');
        await tester.pumpAndSettle();
        final childIndex = browser.cursor;
        nav.pop();
        await tester.pumpAndSettle();
        expect(browser.cursor, parentIndex);
        expect(browser.browserBackCalls, 1);
        await browser.visit(tester, parentIndex);
        nav.pop();
        await tester.pumpAndSettle();
        // The parent was genuinely PUSHed within this browser session and
        // retained the *same* Route object after Back from its child. The
        // original React historySyncPlugin uses browser Back again, keeping
        // both forward entries. Only recreated/direct-entry routes lack this
        // provenance and must use the guarded fallback tested below.
        expect(browser.browserBackCalls, 2);
        expect(browser.cursor, homeIndex);
        expect(browser.entries[parentIndex]['uri'], '/tabs');
        expect(browser.entries[childIndex]['uri'], '/animated-tabs');
        expect(browser.entries[homeIndex]['uri'], '/');
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'direct URL/reload without local PUSH never invokes browser Back at $width',
      (tester) async {
        final browser = await _start(tester, width);
        await browser.visit(tester, 0);
        // Direct-link platform navigation creates an Activity from URL, not
        // from an acknowledged browser PUSH in this session.
        final done = Completer<void>();
        tester.binding.defaultBinaryMessenger.handlePlatformMessage(
          SystemChannels.navigation.name,
          SystemChannels.navigation.codec.encodeMethodCall(
            const MethodCall('pushRouteInformation', {
              'location': '/animated-tabs',
              'state': null,
            }),
          ),
          (_) => done.complete(),
        );
        await tester.pump();
        await done.future;
        await tester.pumpAndSettle();
        expect(find.text('Animated Tabs'), findsOneWidget);
        expect(
          tester.state<NavigatorState>(find.byType(Navigator)).canPop(),
          false,
        );
        expect(browser.browserBackCalls, 0);
        expect(browser.cursor, 0);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('Forward restores the session PUSH provenance at $width', (
      tester,
    ) async {
      final browser = await _start(tester, width);
      final nav = tester.state<NavigatorState>(find.byType(Navigator));
      final rootIndex = browser.cursor;
      nav.pushNamed('/animated-tabs');
      await tester.pumpAndSettle();
      final activityIndex = browser.cursor;
      await browser.visit(tester, rootIndex);
      await browser.visit(tester, activityIndex);
      expect(find.text('Animated Tabs'), findsOneWidget);
      nav.pop();
      await tester.pumpAndSettle();
      // The serialized session and local PUSH identifier prove that this
      // recreated entry has the same in-session predecessor as before Back.
      expect(browser.browserBackCalls, 1);
      expect(browser.cursor, rootIndex);
      expect(browser.entries[activityIndex]['uri'], '/animated-tabs');
      expect(tester.takeException(), isNull);
    });

    testWidgets('foreign session history uses guarded replacement at $width', (
      tester,
    ) async {
      final browser = await _start(tester, width);
      final nav = tester.state<NavigatorState>(find.byType(Navigator));
      final rootIndex = browser.cursor;
      nav.pushNamed('/animated-tabs');
      await tester.pumpAndSettle();
      final activityIndex = browser.cursor;
      await browser.visit(tester, rootIndex);
      final entry = browser.entries[activityIndex];
      final state = Map<dynamic, dynamic>.from(entry['state'] as Map);
      state['seedSessionId'] = 'foreign-session';
      entry['state'] = state;
      await browser.visit(tester, activityIndex);
      nav.pop();
      await tester.pumpAndSettle();
      expect(browser.browserBackCalls, 0);
      expect(browser.replacements, greaterThan(0));
    });
  }
  group('nested activities', () {
    for (final width in [390.0, 800.0]) {
      for (final dismissal in ['confirm', 'escape', 'backdrop']) {
        testWidgets(
          'nested activity restores parent URL after $dismissal at $width',
          (tester) async {
            tester.view.physicalSize = Size(width, 960);
            tester.view.devicePixelRatio = 1;
            addTearDown(tester.view.resetPhysicalSize);
            addTearDown(tester.view.resetDevicePixelRatio);
            final updates = <Map<dynamic, dynamic>>[];
            tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
              SystemChannels.navigation,
              (call) async {
                if (call.method == 'routeInformationUpdated') {
                  updates.add(call.arguments as Map);
                }
                return null;
              },
            );
            addTearDown(
              () => tester.binding.defaultBinaryMessenger
                  .setMockMethodCallHandler(SystemChannels.navigation, null),
            );
            await tester.pumpWidget(const StackflowSpaApp());
            await tester.pumpAndSettle();
            final nav = tester.state<NavigatorState>(find.byType(Navigator));
            nav.pushNamed('/nested-bottom-sheet');
            await tester.pumpAndSettle();
            for (var cycle = 0; cycle < 2; cycle++) {
              await tester.tap(
                find.widgetWithText(SeedButton, 'Open AlertDialog'),
              );
              await tester.pumpAndSettle();
              expect(updates.last['uri'], '/alert-dialog');
              if (dismissal == 'confirm') {
                await tester.tap(find.widgetWithText(SeedButton, '확인'));
              } else if (dismissal == 'escape') {
                await tester.sendKeyEvent(LogicalKeyboardKey.escape);
              } else {
                await tester.tapAt(const Offset(8, 120));
              }
              await tester.pumpAndSettle();
              if (dismissal == 'backdrop') {
                // React AlertDialogRoot defaults to
                // closeOnInteractOutside=false: tapping the backdrop must not
                // dismiss this nested alert or pop its Activity URL.
                expect(find.byType(SeedAlertDialog), findsOneWidget);
                expect(updates.last['uri'], '/alert-dialog');
                await tester.tap(find.widgetWithText(SeedButton, '확인'));
                await tester.pumpAndSettle();
              }
              expect(find.byType(SeedAlertDialog), findsNothing);
              expect(
                find.text('BottomSheet × AlertDialog (Activity)'),
                findsOneWidget,
              );
              expect(updates.last['uri'], '/nested-bottom-sheet');
            }
            await tester.tap(find.widgetWithText(SeedButton, '닫기'));
            await tester.pumpAndSettle();
            expect(find.text('Home'), findsOneWidget);
            expect(updates.last['uri'], '/');
            nav.pushNamed('/nested-bottom-sheet');
            await tester.pumpAndSettle();
            expect(
              find.text('BottomSheet × AlertDialog (Activity)'),
              findsOneWidget,
            );
            expect(updates.last['uri'], '/nested-bottom-sheet');
            await tester.pumpWidget(const SizedBox.shrink());
            await tester.pumpAndSettle();
          },
        );
      }
      testWidgets(
        'browser nested Back keeps the parent and Forward reopens child at $width',
        (tester) async {
          tester.view.physicalSize = Size(width, 960);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          final updates = <Map<dynamic, dynamic>>[];
          tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
            SystemChannels.navigation,
            (call) async {
              if (call.method == 'routeInformationUpdated') {
                updates.add(call.arguments as Map);
              }
              return null;
            },
          );
          addTearDown(
            () => tester.binding.defaultBinaryMessenger
                .setMockMethodCallHandler(SystemChannels.navigation, null),
          );
          await tester.pumpWidget(const StackflowSpaApp());
          await tester.pumpAndSettle();
          final nav = tester.state<NavigatorState>(find.byType(Navigator));
          nav.pushNamed('/nested-bottom-sheet');
          await tester.pumpAndSettle();
          final parent = Map<dynamic, dynamic>.from(updates.last);
          await tester.tap(find.widgetWithText(SeedButton, 'Open AlertDialog'));
          await tester.pumpAndSettle();
          final child = Map<dynamic, dynamic>.from(updates.last);
          await browserVisit(tester, parent);
          expect(find.byType(SeedAlertDialog), findsNothing);
          expect(
            find.text('BottomSheet × AlertDialog (Activity)'),
            findsOneWidget,
          );
          await browserVisit(tester, child);
          expect(find.byType(SeedAlertDialog), findsOneWidget);
          await tester.tap(find.widgetWithText(SeedButton, '확인'));
          await tester.pumpAndSettle();
          expect(find.byType(SeedAlertDialog), findsNothing);
          expect(
            find.text('BottomSheet × AlertDialog (Activity)'),
            findsOneWidget,
          );
          expect(updates.last['uri'], '/nested-bottom-sheet');
          await tester.pumpWidget(const SizedBox.shrink());
          await tester.pumpAndSettle();
        },
      );
      testWidgets('browser Back Forward restores Animated Tabs at $width', (
        tester,
      ) async {
        tester.view.physicalSize = Size(width, 960);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final updates = <Map<dynamic, dynamic>>[];
        final methods = <String>[];
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.navigation,
          (call) async {
            methods.add(call.method);
            if (call.method == 'routeInformationUpdated') {
              updates.add(call.arguments as Map);
            }
            return null;
          },
        );
        addTearDown(
          () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
            SystemChannels.navigation,
            null,
          ),
        );
        await tester.pumpWidget(const StackflowSpaApp());
        await tester.pumpAndSettle();
        final homeEntry = Map<dynamic, dynamic>.from(updates.last);
        final nav = tester.state<NavigatorState>(find.byType(Navigator));
        nav.pushNamed('/side-navigation');
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(
          find.text('성과 리포트'),
          250,
          scrollable: find
              .descendant(
                of: find.byType(SeedSideNavigation),
                matching: find.byType(Scrollable),
              )
              .first,
        );
        await Scrollable.ensureVisible(
          tester.element(find.text('성과 리포트')),
          alignment: 0.4,
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('성과 리포트'));
        await tester.pumpAndSettle();
        await Scrollable.ensureVisible(
          tester.element(find.text('주간 리포트')),
          alignment: 0.4,
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('주간 리포트'));
        await tester.pumpAndSettle();
        expect(
          tester
              .widget<SeedSideNavigation>(find.byType(SeedSideNavigation))
              .selectedId,
          '주간 리포트',
        );
        await browserVisit(tester, homeEntry);
        nav.pushNamed('/animated-tabs');
        await tester.pumpAndSettle();
        await tester.tap(find.text('Tab 2'));
        await tester.pumpAndSettle();
        expect(find.text('Tab 2 content'), findsOneWidget);
        final animatedEntry = Map<dynamic, dynamic>.from(updates.last);
        expect(methods, contains('selectMultiEntryHistory'));
        expect(animatedEntry['state'], isNotNull);
        await browserVisit(tester, homeEntry);
        expect(find.text('Home'), findsOneWidget);
        await browserVisit(tester, animatedEntry);
        expect(find.text('Animated Tabs'), findsOneWidget);
        expect(find.text('Tab 1 content'), findsOneWidget);
        expect(find.text('Tab 2 content'), findsNothing);
        expect(
          nav.widget.observers
              .whereType<SpaGestureObserver>()
              .single
              .activityIndex,
          1,
        );
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpAndSettle();
      });
    }
  });

  group('AppBar Home icon', () {
    testWidgets(
      'Home icon pushes a history entry and Back restores its source',
      (tester) async {
        tester.view.physicalSize = const Size(390, 960);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final updates = <Map<dynamic, dynamic>>[];
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.navigation,
          (call) async {
            if (call.method == 'routeInformationUpdated') {
              updates.add(call.arguments as Map);
            }
            return null;
          },
        );
        addTearDown(
          () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
            SystemChannels.navigation,
            null,
          ),
        );
        await tester.pumpWidget(const StackflowSpaApp());
        await tester.pumpAndSettle();
        final navigator = tester.state<NavigatorState>(find.byType(Navigator));
        navigator.pushNamed('/tabs');
        await tester.pumpAndSettle();
        expect(updates.last['uri'], '/tabs');
        await tester.tap(find.byIcon(Icons.home_outlined));
        await tester.pumpAndSettle();
        expect(updates.last['uri'], '/');
        await navigator.maybePop();
        await tester.pumpAndSettle();
        expect(updates.last['uri'], '/tabs');
      },
    );
  });

  group('Activity transitions and pop requests', () {
    testWidgets(
      'animate false demo skips each selected transition independently',
      (tester) async {
        await _startAtRoute(tester, '/animate-false-test');
        ModalRoute<dynamic> routeAt(int depth) =>
            ModalRoute.of(tester.element(find.text('깊이 $depth')))!;
        final rootPosition = tester.getTopLeft(find.text('깊이 1'));
        await tester.tap(find.text('Push (애니메이션)'));
        await tester.pumpAndSettle();
        expect(routeAt(2).transitionDuration, greaterThan(Duration.zero));
        final exiting = routeAt(2);
        await tester.tap(find.text('Pop (애니메이션 없음)'));
        await tester.pump();
        expect(exiting.animation!.isDismissed, isTrue);
        await tester.pumpAndSettle();
        expect(tester.getTopLeft(find.text('깊이 1')), rootPosition);
        await tester.tap(find.text('Push (애니메이션 없음)'));
        await tester.pump();
        final instantEntrance = routeAt(2);
        expect(instantEntrance.animation!.isCompleted, isTrue);
        expect(instantEntrance.transitionDuration, Duration.zero);
        expect(
          instantEntrance.reverseTransitionDuration,
          greaterThan(Duration.zero),
        );
        await tester.tap(find.text('Pop (애니메이션)'));
        await tester.pump(const Duration(milliseconds: 80));
        expect(instantEntrance.animation!.isDismissed, isFalse);
        await tester.pumpAndSettle();
        expect(tester.getTopLeft(find.text('깊이 1')), rootPosition);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('Pop Test handles two requests from the same route once', (
      tester,
    ) async {
      final navigator = await _startAtRoute(
        tester,
        '/pop-test',
        userAgent: 'iPhone',
      );
      final rootPosition = tester.getTopLeft(find.text('깊이 1'));
      for (var depth = 2; depth <= 3; depth++) {
        await tester.tap(find.text('Push (애니메이션)'));
        await tester.pumpAndSettle();
        expect(find.text('깊이 $depth'), findsOneWidget);
      }
      await tester.tap(find.text('같은 화면에서 Pop 두 번 요청'));
      await tester.pumpAndSettle();
      expect(find.text('깊이 2'), findsOneWidget);
      expect(tester.getTopLeft(find.text('깊이 2')), rootPosition);
      await tester.tap(find.text('같은 화면에서 Pop 두 번 요청'));
      await tester.pumpAndSettle();
      expect(find.text('깊이 1'), findsOneWidget);
      expect(navigator.canPop(), isFalse);
      expect(tester.takeException(), isNull);
    });
  });
}
