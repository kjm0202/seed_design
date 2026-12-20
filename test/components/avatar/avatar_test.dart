import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seed_design/seed_design.dart';

import '../../support/seed_test_fonts.dart';
import '../../support/seed_test_host.dart';

void main() {
  group('Constructor sizing', () {
    test('the 2.2.0 const super.size declarations retain their default', () {
      expect(const _TypedAvatar().size, SeedAvatarSize.size48);
      expect(const _StoredAvatar().configured, SeedAvatarSize.size48);
      expect(const _PlainAvatar().size, SeedAvatarSize.size48);

      const explicit = SeedAvatarSize.size36;
      const key = ValueKey('explicit');
      expect(const _TypedAvatar(key: key, size: explicit).size, explicit);
      expect(
        const _StoredAvatar(key: key, size: explicit).configured,
        explicit,
      );
      expect(const _PlainAvatar(key: key, size: explicit).size, explicit);
    });

    testWidgets('configured size differs from the inherited render size', (
      tester,
    ) async {
      const inherited = SeedAvatar.inheritSize(key: ValueKey('inherited'));
      const explicit = SeedAvatar(
        key: ValueKey('explicit'),
        size: SeedAvatarSize.size48,
      );
      const defaultSize = SeedAvatar(key: ValueKey('default'));

      await tester.pumpWidget(seedAppCentered(inherited));
      expect(tester.getSize(find.byWidget(inherited)), const Size.square(48));

      await tester.pumpWidget(
        seedAppCentered(
          const SeedAvatarStack(
            size: SeedAvatarSize.size24,
            children: [inherited, explicit, defaultSize],
          ),
        ),
      );
      expect(inherited.size, SeedAvatarSize.size48);
      expect(explicit.size, SeedAvatarSize.size48);
      expect(tester.getSize(find.byWidget(inherited)), const Size.square(24));
      expect(tester.getSize(find.byWidget(explicit)), const Size.square(48));
      expect(tester.getSize(find.byWidget(defaultSize)), const Size.square(48));
    });
  });

  group('Placeholders', () {
    setUpAll(loadSeedTestFonts);

    testWidgets('avatar clips empty and custom placeholders in both themes', (
      tester,
    ) async {
      for (final dark in [false, true]) {
        for (final custom in [false, true]) {
          await tester.pumpWidget(
            scaledApp(
              RepaintBoundary(
                key: const Key('avatar'),
                child: SeedAvatar(
                  placeholder: custom
                      ? const ColoredBox(color: Colors.red)
                      : null,
                ),
              ),
              dark: dark,
            ),
          );
          await tester.pumpAndSettle();
          final alpha = await tester.runAsync(() async {
            final image = await tester
                .renderObject<RenderRepaintBoundary>(
                  find.byKey(const Key('avatar')),
                )
                .toImage(pixelRatio: 1);
            final bytes = await image.toByteData(
              format: ui.ImageByteFormat.rawRgba,
            );
            image.dispose();
            return bytes!.getUint8(3);
          });
          expect(
            alpha,
            0,
            reason: 'The circular avatar corner must be transparent.',
          );
        }
      }
    });

    testWidgets('localizes only omitted identity image names', (tester) async {
      const legacyName = 'Identity placeholder';
      const customName = '상점 로고';
      const fallback = _ForwardedIdentityPlaceholder(size: 42);
      const decorative = _ForwardedIdentityPlaceholder(
        size: 42,
        semanticsLabel: null,
      );
      const placeholders = Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          fallback,
          SeedIdentityPlaceholder(size: 42, semanticsLabel: legacyName),
          SeedIdentityPlaceholder(
            size: 42,
            type: SeedIdentityType.business,
            semanticsLabel: customName,
          ),
          decorative,
          SeedAvatar(),
        ],
      );

      expect(fallback.semanticsLabel, legacyName);
      expect(decorative.semanticsLabel, isNull);
      await tester.pumpWidget(seedAppCentered(placeholders));
      expect(
        _imageLabels(tester),
        unorderedEquals([legacyName, legacyName, customName, legacyName]),
      );

      await tester.pumpWidget(koreanAppCentered(placeholders));
      expect(
        _imageLabels(tester),
        unorderedEquals(['기본 프로필 이미지', legacyName, customName, '기본 프로필 이미지']),
      );
      expect(tester.getSize(find.byWidget(decorative)), const Size.square(42));
    });
  });

  group('Badges', () {
    testWidgets('avatar badge follows constrained bounds and stays tappable', (
      tester,
    ) async {
      const badgeKey = ValueKey('badge');
      var taps = 0;

      for (final (bounds, direction, expectedBadge) in [
        (
          const Size.square(48),
          TextDirection.ltr,
          const Rect.fromLTWH(30, 30, 18, 18),
        ),
        (
          const Size.square(24),
          TextDirection.ltr,
          const Rect.fromLTWH(6, 6, 18, 18),
        ),
        (
          const Size(12, 24),
          TextDirection.rtl,
          const Rect.fromLTWH(0, 12, 12, 12),
        ),
        (
          const Size(24, 32),
          TextDirection.rtl,
          const Rect.fromLTWH(0, 14, 18, 18),
        ),
      ]) {
        await tester.pumpWidget(
          seedAppCentered(
            Directionality(
              textDirection: direction,
              child: SizedBox.fromSize(
                size: bounds,
                child: SeedAvatar(
                  badgeAlignment: AlignmentDirectional.bottomEnd,
                  badgeMask: SeedAvatarBadgeMask.circle,
                  badge: GestureDetector(
                    key: badgeKey,
                    behavior: HitTestBehavior.opaque,
                    onTap: () => taps++,
                    child: const SizedBox.expand(),
                  ),
                ),
              ),
            ),
          ),
        );
        final avatar = tester.getRect(find.byType(SeedAvatar));
        final badge = tester.getRect(find.byKey(badgeKey));
        expect(avatar.size, bounds);
        expect(badge.shift(-avatar.topLeft), expectedBadge);
        final previousTaps = taps;
        await tester.tapAt(badge.center);
        expect(taps, previousTaps + 1);
      }
    });

    for (final direction in TextDirection.values) {
      testWidgets('avatar badge bounds and cutout in $direction', (
        tester,
      ) async {
        const boundaryKey = ValueKey('avatar pixels');
        const badgeKey = ValueKey('avatar badge');
        final boundary = find.byKey(boundaryKey);
        final badge = find.byKey(badgeKey);
        final ltr = direction == TextDirection.ltr;

        Future<void> pumpAvatar(
          SeedAvatarSize size,
          SeedAvatarBadgeMask? mask,
        ) => tester.pumpWidget(
          seedAppCentered(
            Directionality(
              textDirection: direction,
              child: RepaintBoundary(
                key: boundaryKey,
                child: SeedAvatar(
                  size: size,
                  borderRadius: BorderRadius.zero,
                  placeholder: const ColoredBox(
                    color: Color(0xff0000ff),
                    child: SizedBox.expand(),
                  ),
                  badge: const ColoredBox(
                    key: badgeKey,
                    color: Color(0xffff0000),
                    child: SizedBox.expand(),
                  ),
                  badgeSize: 12,
                  badgeAlignment: AlignmentDirectional.bottomEnd,
                  badgeMask: mask,
                ),
              ),
            ),
          ),
        );

        const blue = 0x0000ffff;
        for (final mask in [null, SeedAvatarBadgeMask.circle]) {
          await pumpAvatar(SeedAvatarSize.size20, mask);
          expect(tester.getSize(boundary), const Size.square(20));
          expect(badge, findsNothing);
          expect(await _pixels(tester, boundary, [(ltr ? 14 : 6, 14)]), [blue]);

          await pumpAvatar(SeedAvatarSize.size48, mask);
          expect(tester.getSize(boundary), const Size.square(48));
          expect(badge, findsOneWidget);
          expect(
            tester.getRect(badge).shift(-tester.getTopLeft(boundary)),
            Rect.fromLTWH(ltr ? 36 : 0, 36, 12, 12),
          );
          final pixels = await _pixels(tester, boundary, [
            (ltr ? 42 : 6, 42), // Badge center.
            (ltr ? 35 : 12, 42), // Inside mask padding, outside the badge.
            (ltr ? 35 : 12, 35), // Outside the circular cutout at its corner.
            (ltr ? 32 : 15, 42), // Avatar body beyond the mask.
          ]);
          expect(pixels, [0xff0000ff, mask == null ? blue : 0, blue, blue]);
        }
      });
    }
  });

  group('Avatar stack', () {
    testWidgets(
      'SeedAvatarStack stacks avatars with negative gap and stroke separation',
      (tester) async {
        await tester.pumpWidget(
          seedAppCentered(
            SeedAvatarStack(
              size: SeedAvatarSize.medium,
              maxVisible: 2,
              children: const [
                SeedAvatar(placeholder: Text('A')),
                SeedAvatar(placeholder: Text('B')),
                SeedAvatar(placeholder: Text('C')),
              ],
            ),
          ),
        );

        expect(find.byType(SeedAvatarStack), findsOneWidget);
        expect(find.text('A'), findsOneWidget);
        expect(find.text('B'), findsOneWidget);
        expect(find.text('+1'), findsOneWidget);
      },
    );

    testWidgets('mixed avatar sizes determine stack spacing and height', (
      tester,
    ) async {
      Widget stack(SeedAvatarSize size) => koreanAppCentered(
        SeedAvatarStack(
          size: size,
          children: const [
            SeedAvatar.inheritSize(),
            SeedAvatar(size: SeedAvatarSize.size48),
            SeedAvatar(size: SeedAvatarSize.size24),
          ],
        ),
      );
      for (final (size, gap) in [
        (SeedAvatarSize.size64, 16),
        (SeedAvatarSize.size36, 8),
      ]) {
        await tester.pumpWidget(stack(size));
        final avatars = find.byType(SeedAvatar);
        final a = tester.getRect(avatars.at(0));
        final b = tester.getRect(avatars.at(1));
        final c = tester.getRect(avatars.at(2));
        expect(a.size, Size.square(size.dimension));
        expect(b.size, const Size.square(48));
        expect(c.size, const Size.square(24));
        expect(b.left, a.right - gap);
        expect(c.left, b.right - gap);
        expect(a.center.dy, b.center.dy);
        expect(b.center.dy, c.center.dy);
        expect(
          tester.getRect(find.byType(SeedAvatarStack)),
          a.expandToInclude(b).expandToInclude(c),
        );
      }
    });

    testWidgets('ordinary children fill fixed cells beside explicit avatars', (
      tester,
    ) async {
      const icon = ValueKey('icon');
      const text = ValueKey('text');
      const avatar = ValueKey('avatar');
      await tester.pumpWidget(
        seedAppCentered(
          const SeedAvatarStack(
            children: [
              Icon(Icons.person, key: icon, size: 24),
              Text('A', key: text),
              SeedAvatar(key: avatar, size: SeedAvatarSize.size36),
            ],
          ),
        ),
      );
      final iconRect = tester.getRect(find.byKey(icon));
      final textRect = tester.getRect(find.byKey(text));
      final avatarRect = tester.getRect(find.byKey(avatar));
      expect(
        find.ancestor(of: find.byKey(icon), matching: find.byType(ClipOval)),
        findsOneWidget,
      );
      expect(iconRect.size, const Size.square(48));
      expect(textRect.size, const Size.square(48));
      expect(avatarRect.size, const Size.square(36));
      expect(textRect.left, iconRect.right - 12);
      expect(avatarRect.left, textRect.right - 12);
    });

    testWidgets('negative maxVisible behaves like zero', (tester) async {
      for (final limit in [-1, 0]) {
        await tester.pumpWidget(
          seedAppCentered(
            SeedAvatarStack(maxVisible: limit, children: const []),
          ),
        );
        expect(tester.takeException(), isNull);
        expect(tester.getSize(find.byType(SeedAvatarStack)), const Size(0, 48));

        await tester.pumpWidget(
          seedAppCentered(
            SeedAvatarStack(
              maxVisible: limit,
              children: const [SeedAvatar(), SeedAvatar()],
            ),
          ),
        );
        expect(find.byType(SeedAvatar), findsNothing);
        expect(find.text('+2'), findsOneWidget);
        expect(
          tester.getSize(find.byType(SeedAvatarStack)),
          const Size.square(48),
        );
      }
    });

    for (final useGlobalKey in [false, true]) {
      testWidgets(
        'keyed reorder keeps local state (global key: $useGlobalKey)',
        (tester) async {
          final keyB = useGlobalKey ? GlobalKey() : const ValueKey('B');
          Widget subject({required bool reversed}) {
            final a = _StackMember(key: ValueKey('A'), label: 'A');
            final b = _StackMember(key: keyB, label: 'B');
            return seedAppCentered(
              SeedAvatarStack(children: reversed ? [b, a] : [a, b]),
            );
          }

          await tester.pumpWidget(subject(reversed: false));
          await tester.tap(find.text('A 0'));
          await tester.tap(find.text('B 0'));
          await tester.pump();
          expect(find.text('A 1'), findsOneWidget);
          expect(find.text('B 1'), findsOneWidget);
          await tester.pumpWidget(subject(reversed: true));
          expect(find.text('A 1'), findsOneWidget);
          expect(find.text('B 1'), findsOneWidget);
          expect(
            tester.getCenter(find.text('B 1')).dx,
            lessThan(tester.getCenter(find.text('A 1')).dx),
          );
        },
      );
    }

    testWidgets(
      'stacking keeps artwork clipped and the badge corner visible and tappable',
      (tester) async {
        const boundaryKey = ValueKey('avatar paint');
        var taps = 0;
        final avatar = SeedAvatar(
          badge: GestureDetector(
            onTap: () => taps++,
            child: const SizedBox.expand(
              child: ColoredBox(color: Color(0xffff0000)),
            ),
          ),
        );

        for (final child in [
          avatar,
          SeedAvatarStack(children: [avatar]),
          SeedAvatarStack(
            children: [GestureDetector(onTap: () {}, child: avatar)],
          ),
          SeedAvatarStack(
            children: [InkWell(onTap: () {}, child: avatar)],
          ),
          SeedAvatarStack(
            children: [
              SeedAvatarStackItem(child: Builder(builder: (_) => avatar)),
            ],
          ),
        ]) {
          await tester.pumpWidget(
            seedAppCentered(RepaintBoundary(key: boundaryKey, child: child)),
          );
          final boundary = find.byKey(boundaryKey);
          final pixels = await tester.runAsync(() async {
            final image = await tester
                .renderObject<RenderRepaintBoundary>(boundary)
                .toImage();
            final bytes = (await image.toByteData())!;
            final badgePixel = (45 * image.width + 45) * 4;
            final result = (bytes.getUint8(3), bytes.getUint32(badgePixel));
            image.dispose();
            return result;
          });
          expect(pixels, (0, 0xff0000ff));
          final previousTaps = taps;
          await tester.tapAt(
            tester.getTopLeft(boundary) + const Offset(45, 45),
          );
          expect(taps, previousTaps + 1);
        }
      },
    );
  });

  group('Image loading', () {
    testWidgets(
      'badge changes preserve image status and the independent cutout',
      (tester) async {
        final events = <SeedAvatarImageLoadingStatus>[];
        const key = ValueKey('cutout');
        for (final (badge, mask) in [
          (false, false),
          (true, false),
          (true, true),
          (false, true),
          (false, false),
        ]) {
          await tester.pumpWidget(
            seedAppCentered(
              RepaintBoundary(
                key: key,
                child: SeedAvatar(
                  onLoadingStatusChange: events.add,
                  placeholder: const ColoredBox(
                    color: Color(0xffff0000),
                    child: SizedBox.expand(),
                  ),
                  badge: badge ? const SizedBox.expand() : null,
                  badgeMask: mask ? SeedAvatarBadgeMask.circle : null,
                ),
              ),
            ),
          );
          expect(events, [SeedAvatarImageLoadingStatus.error]);
          expect(await _pixels(tester, find.byKey(key), [(36, 36)]), [
            mask ? 0 : 0xff0000ff,
          ]);
        }
      },
    );

    testWidgets('a transparent custom fallback leaves the background visible', (
      tester,
    ) async {
      const key = ValueKey('transparent');
      await tester.pumpWidget(
        seedAppCentered(
          const RepaintBoundary(
            key: key,
            child: SeedAvatar(placeholder: SizedBox.expand()),
          ),
        ),
      );
      expect(await _pixels(tester, find.byKey(key), [(24, 24)]), [0]);
    });

    testWidgets('an empty image description marks a loaded avatar decorative', (
      tester,
    ) async {
      final image = _ControlledAvatarImage();
      final pixel = await _pixel(tester);
      addTearDown(pixel.dispose);
      await tester.pumpWidget(
        seedAppCentered(SeedAvatar(image: image, semanticLabel: '')),
      );
      image.stream.emit(pixel);
      await tester.pump();
      expect(find.byType(RawImage), findsOneWidget);
      expect(_imageLabels(tester), isEmpty);
    });

    testWidgets('avatar keeps its placeholder after a delivered error', (
      tester,
    ) async {
      final provider = _FailingAvatarImage();
      final statuses = <SeedAvatarImageLoadingStatus>[];
      await tester.pumpWidget(
        koreanAppCentered(
          SeedAvatar(image: provider, onLoadingStatusChange: statuses.add),
        ),
      );
      expect(find.byType(SeedIdentityPlaceholder), findsOneWidget);
      expect(statuses, [SeedAvatarImageLoadingStatus.loading]);

      provider.frame.completeError(StateError('Avatar image decoding failed'));
      await tester.pump();

      expect(statuses, [
        SeedAvatarImageLoadingStatus.loading,
        SeedAvatarImageLoadingStatus.error,
      ]);
      expect(find.byType(SeedIdentityPlaceholder), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'placeholder, image semantics and status follow the active provider',
      (tester) async {
        const placeholder = Text('Profile placeholder');
        const alt = 'Profile photograph';
        final first = _ControlledAvatarImage();
        final next = _ControlledAvatarImage();
        final failed = _ControlledAvatarImage();
        final states = <SeedAvatarImageLoadingStatus>[];
        final replacementListenerStates = <SeedAvatarImageLoadingStatus>[];
        final callbackPhase = <SchedulerPhase>[];
        void observe(SeedAvatarImageLoadingStatus status) {
          states.add(status);
          callbackPhase.add(tester.binding.schedulerPhase);
        }

        Widget avatar(
          ImageProvider? provider, {
          bool replaceListener = false,
        }) => seedAppCentered(
          SeedAvatar.inheritSize(
            image: provider,
            placeholder: placeholder,
            semanticLabel: alt,
            onLoadingStatusChange: replaceListener
                ? replacementListenerStates.add
                : observe,
          ),
        );

        await tester.pumpWidget(avatar(first));
        expect(states, [SeedAvatarImageLoadingStatus.loading]);
        expect(find.text(placeholder.data!), findsOneWidget);
        expect(find.bySemanticsLabel(alt), findsNothing);
        await tester.pumpWidget(avatar(first));
        expect(states, hasLength(1));

        final pixel = await _pixel(tester);
        addTearDown(pixel.dispose);
        first.stream.emit(pixel);
        await tester.pump();
        expect(states.last, SeedAvatarImageLoadingStatus.loaded);
        expect(find.text(placeholder.data!), findsNothing);
        expect(
          tester.getSemantics(find.bySemanticsLabel(alt)),
          matchesSemantics(label: alt, isImage: true),
        );
        first.stream.emit(pixel);
        await tester.pump();
        expect(states, hasLength(2));

        first.stream.fail();
        await tester.pump();
        expect(states.last, SeedAvatarImageLoadingStatus.error);
        expect(find.text(placeholder.data!), findsOneWidget);
        expect(find.bySemanticsLabel(alt), findsNothing);

        await tester.pumpWidget(avatar(next));
        expect(states.last, SeedAvatarImageLoadingStatus.loading);
        await tester.pumpWidget(avatar(failed));
        expect(states.last, SeedAvatarImageLoadingStatus.loading);
        final swappedCount = states.length;
        next.stream.emit(pixel);
        await tester.pump();
        expect(states, hasLength(swappedCount));
        expect(find.text(placeholder.data!), findsOneWidget);

        await tester.pumpWidget(avatar(failed, replaceListener: true));
        expect(replacementListenerStates, isEmpty);
        failed.stream.fail();
        await tester.pump();
        failed.stream.fail();
        await tester.pump();
        expect(replacementListenerStates, [SeedAvatarImageLoadingStatus.error]);
        await tester.pumpWidget(avatar(null, replaceListener: true));
        expect(replacementListenerStates, [
          SeedAvatarImageLoadingStatus.error,
          SeedAvatarImageLoadingStatus.error,
        ]);
        expect(states, [
          SeedAvatarImageLoadingStatus.loading,
          SeedAvatarImageLoadingStatus.loaded,
          SeedAvatarImageLoadingStatus.error,
          SeedAvatarImageLoadingStatus.loading,
          SeedAvatarImageLoadingStatus.loading,
        ]);
        expect(callbackPhase, everyElement(SchedulerPhase.postFrameCallbacks));
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('a cached Avatar reports loaded without pending', (
      tester,
    ) async {
      final image = _ControlledAvatarImage();
      final pixel = await _pixel(tester);
      addTearDown(pixel.dispose);
      await tester.pumpWidget(seedAppCentered(SeedAvatar(image: image)));
      image.stream.emit(pixel);
      await tester.pump();
      final states = <SeedAvatarImageLoadingStatus>[];
      await tester.pumpWidget(
        seedAppCentered(
          SeedAvatar(
            key: const ValueKey('cached avatar'),
            image: image,
            semanticLabel: 'Cached image',
            onLoadingStatusChange: states.add,
          ),
        ),
      );
      expect(states, [SeedAvatarImageLoadingStatus.loaded]);
      expect(
        tester.widget<Image>(find.byType(Image)).semanticLabel,
        'Cached image',
      );
    });
  });
}

class _FailingAvatarImage extends ImageProvider<_FailingAvatarImage> {
  final frame = Completer<ImageInfo>();

  @override
  Future<_FailingAvatarImage> obtainKey(ImageConfiguration configuration) =>
      SynchronousFuture(this);

  @override
  ImageStreamCompleter loadImage(
    _FailingAvatarImage key,
    ImageDecoderCallback decode,
  ) => OneFrameImageStreamCompleter(frame.future);
}

class _StackMember extends StatefulWidget {
  const _StackMember({super.key, required this.label});

  final String label;

  @override
  State<_StackMember> createState() => _StackMemberState();
}

class _StackMemberState extends State<_StackMember> {
  int _count = 0;

  @override
  Widget build(BuildContext context) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    onTap: () => setState(() => _count++),
    child: Center(child: Text('${widget.label} $_count')),
  );
}

class _ControlledAvatarImage extends ImageProvider<_ControlledAvatarImage> {
  final stream = _AvatarImageStream();

  @override
  Future<_ControlledAvatarImage> obtainKey(ImageConfiguration configuration) =>
      SynchronousFuture(this);

  @override
  ImageStreamCompleter loadImage(
    _ControlledAvatarImage key,
    ImageDecoderCallback decode,
  ) => stream;
}

class _AvatarImageStream extends ImageStreamCompleter {
  void emit(ui.Image pixel) => setImage(ImageInfo(image: pixel.clone()));

  void fail() => reportError(exception: StateError('Avatar image failed'));
}

Future<ui.Image> _pixel(WidgetTester tester) async =>
    (await tester.runAsync(() async {
      final recorder = ui.PictureRecorder();
      ui.Canvas(recorder).drawColor(Colors.red, ui.BlendMode.src);
      final picture = recorder.endRecording();
      try {
        return await picture.toImage(1, 1);
      } finally {
        picture.dispose();
      }
    }))!;

class _TypedAvatar extends SeedAvatar {
  // Keep the explicit type from the 2.2.0 consumer declaration.
  // ignore: type_init_formals
  const _TypedAvatar({super.key, SeedAvatarSize super.size});
}

class _StoredAvatar extends SeedAvatar {
  const _StoredAvatar({super.key, super.size}) : configured = size;

  final SeedAvatarSize configured;
}

class _PlainAvatar extends SeedAvatar {
  const _PlainAvatar({super.key, super.size});
}

class _ForwardedIdentityPlaceholder extends SeedIdentityPlaceholder {
  const _ForwardedIdentityPlaceholder({super.size, super.semanticsLabel});
}

Future<List<int>> _pixels(
  WidgetTester tester,
  Finder boundary,
  List<(int, int)> points,
) async {
  return (await tester.runAsync(() async {
    final layer = tester.renderObject<RenderRepaintBoundary>(boundary);
    final image = await layer.toImage();
    try {
      final data = (await image.toByteData(
        format: ui.ImageByteFormat.rawRgba,
      ))!;
      return [
        for (final (x, y) in points) data.getUint32((y * image.width + x) * 4),
      ];
    } finally {
      image.dispose();
    }
  }))!;
}

List<String> _imageLabels(WidgetTester tester) {
  final labels = <String>[];
  bool collect(SemanticsNode node) {
    if (node.flagsCollection.isImage) labels.add(node.label);
    node.visitChildren(collect);
    return true;
  }

  final owner = tester.binding.renderViews.single.owner!.semanticsOwner!;
  collect(owner.rootSemanticsNode!);
  return labels;
}
