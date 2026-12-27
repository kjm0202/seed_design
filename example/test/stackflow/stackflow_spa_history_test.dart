import 'dart:async';
import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:seed_design/seed_design.dart';
import 'package:seed_design_example/stackflow_spa/spa_history.dart';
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
          // JS numbers can arrive as doubles on WebAssembly.
          'state': jsonDecode(
            jsonEncode(entry['state']),
            reviver: (_, value) => value is num ? value.toDouble() : value,
          ),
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
  test(
    'Home transition and category selection survive URL and Step round trips',
    () async {
      const parser = SpaHistoryParser();
      for (final (path, key, value) in [
        ('/', 'transitionStyle', 'slideFromRightIOS'),
        ('/category-sheet', 'defaultValue', 'books'),
      ]) {
        final saved = parser.restoreRouteInformation(
          SpaHistory([
            RouteSettings(name: '$path?source=demo', arguments: {key: value}),
          ]),
        );
        expect(saved.uri.queryParameters, {'source': 'demo', key: value});
        final fresh = await parser.parseRouteInformation(
          RouteInformation(uri: saved.uri),
        );
        expect(fresh.activities.single.arguments, {key: value});
        expect(fresh.activities.single.name, '$path?source=demo');
        expect(parser.restoreRouteInformation(fresh).uri, saved.uri);
        final sameSession = await parser.parseRouteInformation(saved);
        expect(sameSession.activities.single.arguments, {key: value});
      }
    },
  );

  for (final width in [390.0, 1640.0]) {
    testWidgets('Back removes a responsive dialog only once at width $width', (
      tester,
    ) async {
      final browser = await _start(tester, width);
      final nav = tester.state<NavigatorState>(find.byType(Navigator));
      final home = browser.cursor;
      nav.pushNamed('/responsive-dialog');
      await tester.pumpAndSettle();
      expect(browser.cursor, home + 1);
      await browser.visit(tester, home);
      expect(find.widgetWithText(SeedChip, 'AppScreen'), findsOneWidget);
      expect(nav.canPop(), isFalse);
      expect(tester.takeException(), isNull);
      await browser.visit(tester, home + 1);
      expect(nav.canPop(), isTrue);
      await browser.visit(tester, home);
      expect(nav.canPop(), isFalse);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('multi-entry Forward keeps Detail above a form sheet', (
    tester,
  ) async {
    final browser = await _start(tester, 390);
    final nav = tester.state<NavigatorState>(find.byType(Navigator));
    nav.pushNamed('/bottom-sheet');
    await tester.pumpAndSettle();
    final parent = browser.cursor;
    await tester.tap(find.widgetWithText(SeedButton, 'ActivityDetail'));
    await tester.pumpAndSettle();
    final child = browser.cursor;
    expect(child, parent + 1);
    await browser.visit(tester, parent - 1);
    await browser.visit(tester, child);
    expect(
      find.widgetWithText(SeedButton, 'ActivityDetail').hitTestable(),
      findsNothing,
    );
    expect(find.text('transitionStyle: fadeIn').hitTestable(), findsOneWidget);
    await browser.visit(tester, parent);
    expect(
      find.widgetWithText(SeedButton, 'ActivityDetail').hitTestable(),
      findsOneWidget,
    );
    await browser.visit(tester, parent - 1);
    expect(find.byType(SeedBottomSheet), findsNothing);
  });

  testWidgets('multi-entry Forward restores the parent sheet below its child', (
    tester,
  ) async {
    final browser = await _start(tester, 390);
    final nav = tester.state<NavigatorState>(find.byType(Navigator));
    nav.pushNamed('/nested-bottom-sheet');
    await tester.pumpAndSettle();
    final parent = browser.cursor;
    await tester.tap(find.widgetWithText(SeedButton, 'Open AlertDialog'));
    await tester.pumpAndSettle();
    final child = browser.cursor;
    expect(child, parent + 1);
    await browser.visit(tester, parent - 1);
    expect(find.byType(SeedBottomSheet), findsNothing);
    await browser.visit(tester, child);
    expect(find.text('확인').hitTestable(), findsOneWidget);
    expect(find.text('Open AlertDialog').hitTestable(), findsNothing);
    await browser.visit(tester, parent);
    expect(find.text('Open AlertDialog').hitTestable(), findsOneWidget);
    expect(find.byType(SeedAlertDialog), findsNothing);
    await browser.visit(tester, parent - 1);
    expect(find.byType(SeedBottomSheet), findsNothing);
  });

  for (final (route, trigger, close) in [
    ('/', 'Alert Dialog (step)', '확인'),
    ('/list-item-button', 'none-title-none', '닫기'),
    ('/swipeable-tabs', 'AlertDialog (step)', '확인'),
  ]) {
    testWidgets('$route alert records one Step and ignores the backdrop', (
      tester,
    ) async {
      final browser = await _start(tester, 390);
      if (route == '/') {
        await tester.tap(find.widgetWithText(SeedChip, 'Dialog'));
      } else {
        tester.state<NavigatorState>(find.byType(Navigator)).pushNamed(route);
      }
      await tester.pumpAndSettle();
      final base = browser.cursor;
      await tester.tap(find.text(trigger).hitTestable().first);
      await tester.pumpAndSettle();
      expect(browser.entries.last['uri'], '$route?alert-dialog=open');
      expect(browser.cursor, base + 1);
      await tester.tapAt(const Offset(4, 34));
      await tester.pumpAndSettle();
      expect(find.byType(SeedAlertDialog), findsOneWidget);
      final closeButton = find.widgetWithText(SeedButton, close);
      expect(
        tester.widget<SeedButton>(closeButton).variant,
        SeedButtonVariant.neutralSolid,
      );
      await tester.tap(closeButton);
      await tester.pumpAndSettle();
      expect(browser.browserBackCalls, 1);
      await browser.visit(tester, base);
      expect(find.byType(SeedAlertDialog), findsNothing);
      await browser.visit(tester, base + 1);
      expect(find.byType(SeedAlertDialog), findsOneWidget);
    });
  }

  testWidgets('Home pushes the destination after the alert Step popstate', (
    tester,
  ) async {
    final browser = await _start(tester, 390);
    await tester.tap(find.widgetWithText(SeedChip, 'Dialog'));
    await tester.pumpAndSettle();
    final base = browser.cursor;
    await tester.tap(find.text('Alert Dialog (step)'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(SeedButton, 'ActivityChipButton'));
    await tester.pumpAndSettle();
    expect(browser.browserBackCalls, 1);
    await browser.visit(tester, base);
    expect(browser.entries.last['uri'], '/chip-button');
    await browser.visit(tester, base);
    expect(find.byType(SeedAlertDialog), findsNothing);
  });

  testWidgets('Forward restores the numeric article argument and PUSH', (
    tester,
  ) async {
    final browser = await _start(tester, 390);
    final nav = tester.state<NavigatorState>(find.byType(Navigator));
    final root = browser.cursor;
    nav.pushNamed('/demo/article-detail', arguments: 3);
    await tester.pumpAndSettle();
    await browser.visit(tester, root);
    await browser.visit(tester, root + 1);
    final history = SpaHistoryDelegate.of(nav.context).currentConfiguration;
    expect(history.activities, hasLength(2));
    expect(history.activities.last.arguments, isA<int>());
    expect(history.activities.last.arguments, 3);
    nav.pop();
    await tester.pumpAndSettle();
    expect(browser.browserBackCalls, 1);
  });

  testWidgets('unknown integral browser IDs cannot restore a PUSH', (
    tester,
  ) async {
    final browser = await _start(tester, 390);
    final nav = tester.state<NavigatorState>(find.byType(Navigator));
    final root = browser.cursor;
    nav.pushNamed('/animated-tabs');
    await tester.pumpAndSettle();
    await browser.visit(tester, root);
    final state = browser.entries[root + 1]['state'] as Map;
    state['seedLocalActivityIds'] = [null, 999];
    state['seedActivityStateIds'] = [0, 999];
    await browser.visit(tester, root + 1);
    final history = SpaHistoryDelegate.of(nav.context).currentConfiguration;
    expect(history.activityStateIds.last, isNot(999));
    expect(history.localActivityIds.last, isNull);
    nav.pop();
    await tester.pumpAndSettle();
    expect(browser.browserBackCalls, 0);
  });

  test('malformed browser IDs cannot become activity owners', () async {
    for (final invalid in [
      0.5,
      -0.5,
      double.infinity,
      -double.infinity,
      9007199254740992,
      double.nan,
      '0',
      false,
    ]) {
      final history = await const SpaHistoryParser().parseRouteInformation(
        RouteInformation(
          uri: Uri.parse('/pop-test'),
          state: {
            'seedActivities': [
              {'name': '/pop-test'},
            ],
            'seedLocalActivityIds': [invalid],
            'seedActivityStateIds': [invalid],
          },
        ),
      );
      expect(history.localActivityIds, [null]);
      expect(history.activityStateIds, [null]);
    }
  });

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
  group('nested Step', () {
    const path = '/bottom-sheet-with-alert-dialog-step';
    const sheet = '$path?bottom-sheet=open';
    const both = '$sheet&alert-dialog=open';

    Future<void> tapButton(WidgetTester tester, String label) async {
      await tester.tap(find.widgetWithText(SeedButton, label).hitTestable());
      await tester.pumpAndSettle();
    }

    testWidgets(
      'an alert push does not give a direct-entry sheet a browser predecessor',
      (tester) async {
        tester.platformDispatcher.defaultRouteNameTestValue = sheet;
        addTearDown(tester.platformDispatcher.clearDefaultRouteNameTestValue);
        final browser = await _start(tester, 390);
        final base = browser.cursor;
        await tapButton(tester, 'Open AlertDialog');
        expect(browser.entries[base + 1]['uri'], both);
        await tapButton(tester, '닫기');
        expect(browser.browserBackCalls, 1);
        await browser.visit(tester, base);
        expect(find.byType(SeedAlertDialog), findsNothing);
        expect(find.byType(SeedBottomSheet), findsOneWidget);
        await tapButton(tester, '닫기');
        expect(browser.browserBackCalls, 1);
        expect(browser.entries[base]['uri'], path);
        expect(find.byType(SeedBottomSheet), findsNothing);
      },
    );

    for (final dismissal in ['sheet only', 'alert footer', 'alert backdrop']) {
      testWidgets('$dismissal pops one browser entry per close', (
        tester,
      ) async {
        final browser = await _start(tester, 390);
        tester.state<NavigatorState>(find.byType(Navigator)).pushNamed(path);
        await tester.pumpAndSettle();
        final base = browser.cursor;
        await tapButton(tester, 'Open BottomSheet');
        expect(browser.entries[base + 1]['uri'], sheet);
        if (dismissal != 'sheet only') {
          await tapButton(tester, 'Open AlertDialog');
          expect(browser.entries[base + 2]['uri'], both);
          if (dismissal == 'alert footer') {
            await tapButton(tester, '닫기');
          } else {
            await tester.tapAt(const Offset(8, 120));
            await tester.pumpAndSettle();
          }
          expect(browser.browserBackCalls, 1);
          expect(browser.cursor, base + 1);
          await browser.visit(tester, browser.cursor);
          expect(find.byType(SeedAlertDialog), findsNothing);
          expect(find.byType(SeedBottomSheet), findsOneWidget);
          await browser.visit(tester, base + 2);
          expect(find.byType(SeedAlertDialog), findsOneWidget);
          await browser.visit(tester, base + 1);
          expect(find.byType(SeedAlertDialog), findsNothing);
          expect(browser.browserBackCalls, 1);
        }
        await tapButton(tester, '닫기');
        expect(browser.browserBackCalls, dismissal == 'sheet only' ? 1 : 2);
        expect(browser.cursor, base);
        await browser.visit(tester, base);
        expect(browser.entries[base]['uri'], path);
        expect(find.byType(SeedBottomSheet), findsNothing);
        await browser.visit(tester, base + 1);
        expect(find.byType(SeedBottomSheet), findsOneWidget);
      });
    }

    testWidgets(
      'deep link replaces each closed key and stays closed on reload',
      (tester) async {
        tester.platformDispatcher.defaultRouteNameTestValue = both;
        addTearDown(tester.platformDispatcher.clearDefaultRouteNameTestValue);
        final browser = await _start(tester, 390);
        expect(find.byType(SeedAlertDialog), findsOneWidget);
        await tapButton(tester, '닫기');
        expect(browser.entries[browser.cursor]['uri'], sheet);
        expect(find.byType(SeedBottomSheet), findsOneWidget);
        await tapButton(tester, '닫기');
        expect(browser.browserBackCalls, 0);
        final url = browser.entries[browser.cursor]['uri'] as String;
        expect(url, path);
        await tester.pumpWidget(const SizedBox.shrink());
        await _startAtRoute(tester, url);
        expect(find.byType(SeedBottomSheet), findsNothing);
        await tapButton(tester, 'Open BottomSheet');
        expect(find.byType(SeedBottomSheet), findsOneWidget);
      },
    );
  });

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
    testWidgets('animation diagnostics measure the preceding regular page', (
      tester,
    ) async {
      final nav = await _startAtRoute(
        tester,
        '/accordion',
        userAgent: 'iPhone',
      );
      nav.pushNamed('/animate-false-test');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 90));
      await tester.pump();
      final status = find.textContaining('최상단   ');
      Semantics announcement() => tester.widget<Semantics>(
        find
            .ancestor(
              of: status,
              matching: find.byWidgetPredicate(
                (widget) =>
                    widget is Semantics && widget.properties.liveRegion != null,
              ),
            )
            .first,
      );
      expect(announcement().properties.liveRegion, isFalse);
      await tester.pumpAndSettle();
      expect(announcement().properties.liveRegion, isTrue);
      expect(
        tester.widget<Text>(status).data,
        contains('최상단   0.0%\n바로 뒤   -30.0%'),
      );
      await tester.tap(find.text('Push (애니메이션 없음)'));
      await tester.pumpAndSettle();
      expect(tester.widget<Text>(status).data, contains('바로 뒤   -30.0%'));
      nav.pop();
      await tester.pumpAndSettle();
      expect(tester.widget<Text>(status).data, contains('바로 뒤   -30.0%'));
    });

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

    const push = '화면 더 쌓기 (push) → 깊이 +1';
    const popOne = 'pop() — 한 번 → 깊이 -1';
    const popTwo = 'pop(2) — 한 번에 2개 → 깊이 -2';
    const popTwice = 'pop(); pop(); — 두 번 호출 → 깊이 -2 (stackflow 기본)';

    testWidgets(
      'Pop Test lands at the original position after both double pops',
      (tester) async {
        final navigator = await _startAtRoute(
          tester,
          '/pop-test',
          userAgent: 'iPhone',
        );
        tester.view.physicalSize = const Size(390, 844);
        await tester.pumpAndSettle();
        final rootPosition = tester.getTopLeft(find.text('깊이 1'));
        Future<void> act(String label, int depth) async {
          await tester.tap(find.text(label));
          await tester.pumpAndSettle();
          final heading = find.text('깊이 $depth');
          expect(tester.getTopLeft(heading), rootPosition);
          expect(ModalRoute.of(tester.element(heading))!.isCurrent, isTrue);
          expect(find.text('현재 스택 깊이 (이 화면은 스택의 $depth번째)'), findsOneWidget);
        }

        await act(push, 2);
        await act(push, 3);
        await act(push, 4);
        await act(popTwo, 2);
        await act(push, 3);
        await act(popTwice, 1);
        for (final label in [popOne, popTwo, popTwice]) {
          await act(push, 2);
          await act(label, 1);
          await act(label, 1);
          expect(navigator.canPop(), isFalse);
        }
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('Pop Test overlaps exits and ignores stale requests', (
      tester,
    ) async {
      final navigator = await _startAtRoute(
        tester,
        '/pop-test',
        userAgent: 'iPhone',
      );
      for (var depth = 2; depth <= 4; depth++) {
        await tester.tap(find.text(push));
        await tester.pumpAndSettle();
      }
      final exiting = ModalRoute.of(tester.element(find.text('깊이 4')))!;
      await tester.tap(find.text(popTwo));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(exiting.animation!.isDismissed, isFalse);
      expect(
        ModalRoute.of(tester.element(find.text('깊이 2', skipOffstage: false)))!
            .isCurrent,
        isTrue,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text(push));
      await tester.pumpAndSettle();
      await tester.tap(find.text(popTwice));
      navigator.pushNamed('/accordion');
      await tester.pumpAndSettle();
      expect(find.text('Accordion'), findsOneWidget);
      navigator.pop();
      await tester.pumpAndSettle();
      expect(find.text('깊이 2'), findsOneWidget);
    });

    for (final action in [popTwo, popTwice]) {
      testWidgets('Pop Test preserves Back and Forward entries for $action', (
        tester,
      ) async {
        tester.platformDispatcher.defaultRouteNameTestValue = '/pop-test';
        addTearDown(tester.platformDispatcher.clearDefaultRouteNameTestValue);
        final browser = await _start(tester, 390);
        final root = browser.cursor;
        for (var depth = 2; depth <= 4; depth++) {
          await tester.tap(find.text(push));
          await tester.pumpAndSettle();
          expect(browser.cursor, root + depth - 1);
        }
        final exiting = ModalRoute.of(tester.element(find.text('깊이 4')))!;
        await tester.tap(find.text(action));
        await tester.pump();
        expect(browser.cursor, root + 2);
        // Even a delayed popstate must retain the intermediate Forward entry.
        await tester.pumpAndSettle();
        expect(find.text('깊이 3'), findsOneWidget);
        await browser.visit(tester, browser.cursor);
        expect(browser.browserBackCalls, 2);
        expect(browser.cursor, root + 1);
        await browser.visit(tester, browser.cursor);
        expect(find.text('깊이 2'), findsOneWidget);
        expect(exiting.isActive, isFalse);
        await browser.visit(tester, root + 2);
        await browser.visit(tester, root + 3);
        final state = browser.entries[browser.cursor]['state'] as Map;
        expect(state['seedLocalActivityIds'], [null, 0, 1, 2]);
        expect(state['seedActivityStateIds'], [0, 1, 2, 3]);
        await tester.tap(find.text(popTwice));
        await tester.pumpAndSettle();
        expect(browser.cursor, root + 2);
        await browser.visit(tester, browser.cursor);
        expect(browser.browserBackCalls, 4);
        expect(browser.cursor, root + 1);
        await browser.visit(tester, browser.cursor);
        expect(find.text('깊이 2'), findsOneWidget);
        for (final depth in [4, 3, 2, 1]) {
          await browser.visit(tester, root + depth - 1);
          expect(find.text('깊이 $depth'), findsOneWidget);
          expect(browser.entries[browser.cursor]['uri'], '/pop-test');
        }
        expect(tester.takeException(), isNull);
      });
    }
  });
}
