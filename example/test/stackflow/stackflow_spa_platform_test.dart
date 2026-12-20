import 'dart:convert';

import 'package:desktop_drop/desktop_drop.dart';
import 'package:file_selector_platform_interface/file_selector_platform_interface.dart';
import 'package:flutter/foundation.dart'
    show debugDefaultTargetPlatformOverride;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:seed_design/seed_design.dart';
import 'package:seed_design_example/stackflow_spa/stackflow_spa.dart';
import 'package:url_launcher_platform_interface/link.dart';
import 'package:url_launcher_platform_interface/url_launcher_platform_interface.dart';

import '../support/attachment_showcase.dart';

class Picker extends FileSelectorPlatform {
  List<XFile> files = [];
  List<XTypeGroup>? accepted;
  @override
  Future<List<XFile>> openFiles({
    List<XTypeGroup>? acceptedTypeGroups,
    String? initialDirectory,
    String? confirmButtonText,
  }) async {
    accepted = acceptedTypeGroups;
    return files;
  }
}

class Launcher extends UrlLauncherPlatform {
  @override
  LinkDelegate? get linkDelegate => null;
  String? url;
  LaunchOptions? options;
  @override
  Future<bool> launchUrl(String url, LaunchOptions options) async {
    this.url = url;
    this.options = options;
    return true;
  }
}

XFile image(String name) => XFile.fromData(
  attachmentPng,
  name: name,
  path: name,
  mimeType: 'image/png',
);

const _androidUa =
    'Mozilla/5.0 (Linux; Android 14; Pixel 8) AppleWebKit/537.36 '
    '(KHTML, like Gecko) Chrome/130.0 Mobile Safari/537.36';
const _macUa =
    'Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 '
    '(KHTML, like Gecko) Chrome/130.0 Safari/537.36';
const _iphoneUa =
    'Mozilla/5.0 (iPhone; CPU iPhone OS 18_0 like Mac OS X) '
    'AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.0 Mobile/15E148';

Future<void> _openWithUa(
  WidgetTester tester,
  String path,
  String userAgent,
) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    StackflowSpaApp(debugBrowserUserAgentOverride: userAgent),
  );
  await tester.pumpAndSettle();
  tester.state<NavigatorState>(find.byType(Navigator)).pushNamed(path);
  await tester.pumpAndSettle();
}

Future<NavigatorState> _openRootWithUa(
  WidgetTester tester,
  String path,
  String userAgent,
) async {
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
  testWidgets(
    'attachment picker uses actual names/bytes and rejects nonimages',
    (tester) async {
      final previous = FileSelectorPlatform.instance;
      final picker = Picker()
        ..files = [
          image('receipt.png'),
          XFile.fromData(
            utf8.encode('text'),
            name: 'notes.txt',
            path: 'notes.txt',
            mimeType: 'text/plain',
          ),
        ];
      FileSelectorPlatform.instance = picker;
      addTearDown(() => FileSelectorPlatform.instance = previous);
      await openShowcaseRoute(tester, '/attachment-field');
      final input = find.byType(SeedAttachmentInput).first;
      await tester.tap(
        find.descendant(of: input, matching: find.byType(SeedPressable)).first,
      );
      await pumpFileReads(
        tester,
        ready: () => find.textContaining('이미지 파일만').evaluate().isNotEmpty,
      );
      await tester.pumpAndSettle();
      final entry = tester.widget<SeedAttachmentInput>(input).items.single;
      expect(entry.name, 'receipt.png');
      expect(entry.imageProvider, isA<MemoryImage>());
      expect(picker.accepted!.single.mimeTypes, ['image/*']);
      expect(find.textContaining('이미지 파일만'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'Form attachments enforce maximum count and cancellation adds nothing',
    (tester) async {
      final previous = FileSelectorPlatform.instance;
      final picker = Picker();
      FileSelectorPlatform.instance = picker;
      addTearDown(() => FileSelectorPlatform.instance = previous);
      await openShowcaseRoute(tester, '/form');
      final input = find.byType(SeedAttachmentInput);
      await tester.ensureVisible(input);
      final trigger = find
          .descendant(of: input, matching: find.byType(SeedPressable))
          .first;
      await tester.tap(trigger);
      await tester.pumpAndSettle();
      expect(tester.widget<SeedAttachmentInput>(input).items, isEmpty);
      picker.files = [for (var i = 0; i < 5; i++) image('image-$i.png')];
      await tester.tap(trigger);
      await pumpFileReads(
        tester,
        ready: () =>
            tester.widget<SeedAttachmentInput>(input).items.length == 3,
      );
      await tester.pumpAndSettle();
      expect(tester.widget<SeedAttachmentInput>(input).items.length, 3);
      expect(
        tester.widget<SeedAttachmentInput>(input).items.map((e) => e.name),
        ['image-0.png', 'image-1.png', 'image-2.png'],
      );
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'dropzone receives real dropped files through the same validation path',
    (tester) async {
      await openShowcaseRoute(tester, '/attachment-field');
      final field = find.byWidgetPredicate(
        (widget) =>
            widget is SeedAttachmentField &&
            widget.label == 'AttachmentDropzone (image/*)',
      );
      final target = find.descendant(
        of: field,
        matching: find.byType(DropTarget),
      );
      await tester.ensureVisible(target);
      final drop = tester.widget<DropTarget>(target);
      expect(drop.enable, isTrue);
      expect(drop.child, isA<SeedAttachmentDropzone>());
      drop.onDragDone!(
        DropDoneDetails(
          files: [
            DropItemFile.fromData(
              attachmentPng,
              name: 'dropped.png',
              path: 'dropped.png',
              mimeType: 'image/png',
            ),
          ],
          localPosition: Offset.zero,
          globalPosition: Offset.zero,
        ),
      );
      final input = find.descendant(
        of: field,
        matching: find.byType(SeedAttachmentInput),
      );
      await pumpFileReads(
        tester,
        ready: () => tester.widget<SeedAttachmentInput>(input).items.isNotEmpty,
      );
      await tester.pumpAndSettle();
      expect(
        tester.widget<SeedAttachmentInput>(input).items.single.name,
        'dropped.png',
      );
      final previous = FileSelectorPlatform.instance;
      final picker = Picker()..files = [image('chosen.png')];
      FileSelectorPlatform.instance = picker;
      addTearDown(() => FileSelectorPlatform.instance = previous);
      final button = find.descendant(
        of: target,
        matching: find.byType(SeedButton),
      );
      await tester.ensureVisible(button);
      await tester.tap(button);
      await pumpFileReads(
        tester,
        ready: () =>
            tester.widget<SeedAttachmentInput>(input).items.length == 2,
      );
      await tester.pumpAndSettle();
      expect(picker.accepted!.single.mimeTypes, ['image/*']);
      expect(
        tester.widget<SeedAttachmentInput>(input).items.map((e) => e.name),
        ['dropped.png', 'chosen.png'],
      );
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'ListLinkItem opens the external destination in a new browser tab',
    (tester) async {
      final previous = UrlLauncherPlatform.instance;
      final launcher = Launcher();
      UrlLauncherPlatform.instance = launcher;
      addTearDown(() => UrlLauncherPlatform.instance = previous);
      await openShowcaseRoute(tester, '/list-item-link');
      await tester.tap(find.byType(SeedListItem).first);
      await tester.pumpAndSettle();
      expect(launcher.url, 'https://example.com');
      expect(launcher.options!.webOnlyWindowName, '_blank');
      expect(tester.takeException(), isNull);
    },
  );

  group('App Bar web user agent', () {
    // Flutter web reports iOS for a "Mac*" navigator.platform with more than
    // two touch points (a Mac browser emulating a phone). The official SPA
    // only looks at the userAgent.
    for (final (name, ua, enginePlatform) in [
      ('Android UA on a touch-emulating Mac', _androidUa, TargetPlatform.iOS),
      ('desktop Mac UA', _macUa, TargetPlatform.macOS),
    ]) {
      testWidgets('$name left-aligns the title after the left slot', (
        tester,
      ) async {
        debugDefaultTargetPlatformOverride = enginePlatform;
        addTearDown(() => debugDefaultTargetPlatformOverride = null);
        await _openWithUa(tester, '/app-bar-text-button', ua);
        final cancel = tester.getRect(find.text('취소'));
        final done = tester.getRect(find.text('완료'));
        final title = tester.getRect(find.text('작성하기'));
        // Official android: "취소" at x=16, title at x=59.7 (16px
        // AppBarLeft padding-right minus the -10px button margin), "완료"
        // ends at 374.
        expect(cancel.left, closeTo(16, 0.01));
        expect(title.left, closeTo(cancel.right + 16, 0.01));
        expect(done.right, closeTo(374, 0.01));
        expect(
          Theme.of(tester.element(find.text('작성하기'))).platform,
          TargetPlatform.android,
        );
        debugDefaultTargetPlatformOverride = null;
      });
    }

    testWidgets('iPhone UA centers the title', (tester) async {
      await _openWithUa(tester, '/app-bar-text-button', _iphoneUa);
      expect(tester.getCenter(find.text('작성하기')).dx, closeTo(195, 0.5));
    });
  });

  group('Menu and Popover title alignment', () {
    for (final (path, title) in [('/popover', 'Popover'), ('/menu', 'Menu')]) {
      for (final (userAgent, centered) in [
        ('iPhone', true),
        ('Android', false),
      ]) {
        testWidgets(
          '$path uses the $userAgent title alignment on root and push',
          (tester) async {
            final navigator = await _openRootWithUa(tester, path, userAgent);
            void checkTitle() {
              final bar = find.byType(SeedTopNavigation);
              final text = find.descendant(of: bar, matching: find.text(title));
              final delta =
                  (tester.getCenter(bar).dx - tester.getCenter(text).dx).abs();
              expect(delta, centered ? lessThan(1) : greaterThan(100));
            }

            checkTitle();
            navigator.pushNamed(path);
            await tester.pumpAndSettle();
            checkTitle();
            expect(tester.takeException(), isNull);
          },
        );
      }
    }
  });
}
