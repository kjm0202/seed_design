import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show SynchronousFuture;
import 'package:material_ui/material_ui.dart';
import 'package:seed_design/seed_design.dart';

import 'spa_history.dart';
import 'spa_routes.dart';
import 'stackflow_spa.dart' show StackflowSpaApp;

Widget? buildDiagnosticPage(String activity) => switch (activity) {
  'ActivityAnimateFalseTest' => const _StackDiagnostic(),
  'ActivityPopTest' => const _PopTest(),
  'ActivityE2EImageBehavior' => const _ImageBehaviorDiagnostic(),
  _ => null,
};

class _StackDiagnostic extends StatefulWidget {
  const _StackDiagnostic();

  @override
  State<_StackDiagnostic> createState() => _StackDiagnosticState();
}

class _StackDiagnosticState extends State<_StackDiagnostic> {
  late final _route = ModalRoute.of(context)!;
  late final _history = SpaHistoryDelegate.of(context);
  late final _depth =
      _history.currentConfiguration.activities.indexOf(_route.settings) + 1;
  String _top = '측정 중';
  String _behind = '—';
  bool _settled = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _measure();
  }

  void _measure() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_route.isCurrent) return;
      final overlay = Navigator.of(context).overlay!.context.findRenderObject();
      String position(ModalRoute<dynamic>? route) {
        final layer = route?.subtreeContext;
        if (layer == null || !layer.mounted) return '—';
        final box = layer.findRenderObject();
        if (box is! RenderBox || !box.hasSize || box.size.width == 0) {
          return '—';
        }
        final x = box.localToGlobal(Offset.zero, ancestor: overlay).dx;
        return '${(100 * x / box.size.width).toStringAsFixed(1)}%';
      }

      final top = position(_route);
      final behind = position(_history.precedingActivity(_route));
      final settled =
          !_route.animation!.isAnimating &&
          !_route.secondaryAnimation!.isAnimating;
      if (_top != top || _behind != behind || _settled != settled) {
        setState(() {
          _top = top;
          _behind = behind;
          _settled = settled;
        });
      }
      if (!settled) _measure();
    });
  }

  @override
  Widget build(BuildContext context) {
    final navigator = Navigator.of(context);
    final route = ModalRoute.of(context)!;

    void push({bool animate = true}) => navigator.pushNamed(
      route.settings.name!,
      arguments: animate ? null : const {'animate': false},
    );

    void pop({bool animate = true}) {
      // A second request from this Activity must not dismiss its predecessor.
      if (!route.isCurrent || route.isFirst) return;
      if (!animate && route is SpaCupertinoRoute) route.skipExitAnimation();
      navigator.pop();
    }

    return Column(
      children: [
        SizedBox(
          height: 8,
          child: LayoutBuilder(
            builder: (_, constraints) => DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.centerLeft,
                  // One 48px repeat in the [-1, 1] alignment range.
                  end: Alignment(-1 + 2 * 48 / constraints.maxWidth, 0),
                  tileMode: TileMode.repeated,
                  colors: const [
                    Color(0xffff6f0f),
                    Color(0xffff6f0f),
                    Color(0xffffd8b8),
                    Color(0xffffd8b8),
                  ],
                  stops: const [0, .5, .5, 1],
                ),
              ),
              child: const SizedBox.expand(),
            ),
          ),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Align(
                alignment: Alignment.topCenter,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 600),
                  child: Column(
                    spacing: 12,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        '깊이 $_depth',
                        style: const TextStyle(
                          fontSize: 56,
                          height: 1,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const Text('위 줄무늬 띠가 화면 오른쪽 끝까지 닿아 있으면 정상입니다.'),
                      Semantics(
                        liveRegion: _settled,
                        child: Container(
                          decoration: BoxDecoration(
                            color: context.seedColor.bg.neutralWeak,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          padding: const EdgeInsets.all(12),
                          child: Text(
                            '최상단   $_top\n바로 뒤   $_behind\n정상 위치는 최상단 0%, 바로 뒤 −30%입니다.',
                            style: context.seedTypography.t3Regular,
                          ),
                        ),
                      ),
                      Text(
                        '시나리오 A — 애니메이션 없이 돌아오기',
                        style: context.seedTypography.t4Bold,
                      ),
                      SeedButton(
                        label: 'Push (애니메이션)',
                        size: SeedButtonSize.large,
                        onPressed: push,
                      ),
                      SeedButton(
                        label: 'Pop (애니메이션 없음)',
                        size: SeedButtonSize.large,
                        variant: SeedButtonVariant.neutralSolid,
                        onPressed: route.isFirst
                            ? null
                            : () => pop(animate: false),
                      ),
                      Text(
                        '시나리오 B — 애니메이션 없이 열기',
                        style: context.seedTypography.t4Bold,
                      ),
                      SeedButton(
                        label: 'Push (애니메이션 없음)',
                        size: SeedButtonSize.large,
                        onPressed: () => push(animate: false),
                      ),
                      SeedButton(
                        label: 'Pop (애니메이션)',
                        size: SeedButtonSize.large,
                        variant: SeedButtonVariant.neutralSolid,
                        onPressed: route.isFirst ? null : pop,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _PopTest extends StatefulWidget {
  const _PopTest();

  @override
  State<_PopTest> createState() => _PopTestState();
}

class _PopTestState extends State<_PopTest> {
  // Forward may mount several routes together. Freeze this route's position
  // rather than the total depth of the restored stack.
  late final depth =
      SpaHistoryDelegate.of(context).currentConfiguration.activities
          .indexOf(ModalRoute.of(context)!.settings) +
      1;

  @override
  Widget build(BuildContext context) {
    final navigator = Navigator.of(context);
    final route = ModalRoute.of(context)!;

    void pop({bool twice = false, bool batch = false}) {
      if (!route.isCurrent || route.isFirst) return;
      if (!twice && !batch) {
        navigator.pop();
        return;
      }

      // A batch is one popUntil on a native Navigator. On the web the
      // official historySyncPlugin queues a history.back() per entry for
      // either action. A single history.go(-2) could also leave this app
      // when only the top entry was pushed within the current session.
      final app = context.findAncestorWidgetOfExactType<StackflowSpaApp>();
      if (batch && app?.onBrowserBack == null) {
        var remaining = 2;
        navigator.popUntil((current) => current.isFirst || remaining-- == 0);
        return;
      }

      // A browser Back publishes its predecessor through the provider, while
      // native pops publish through the delegate. Wait for that history update
      // so the second pop keeps both Forward entries, even with slow popstate.
      final router = Router.of(context);
      final history = Listenable.merge([
        router.routeInformationProvider,
        router.routerDelegate,
      ]);
      navigator.popUntil((previous) {
        if (previous == route) return false;
        if (previous.isFirst) return true;

        Future<void> popPrevious() async {
          history.removeListener(popPrevious);
          await WidgetsBinding.instance.endOfFrame;
          if (previous.isCurrent && !previous.isFirst) navigator.pop();
        }

        history.addListener(popPrevious);
        previous.popped.then((_) => history.removeListener(popPrevious));
        return true;
      });
    }

    const muted = Color(0xff868b94);
    // Keep the depth change visible on the batch-pop button at 320dp.
    final inset = ((MediaQuery.sizeOf(context).width - 288) / 2).clamp(
      16.0,
      20.0,
    );
    final textInset = EdgeInsets.symmetric(horizontal: 20 - inset);
    return ListView(
      padding: EdgeInsets.symmetric(horizontal: inset, vertical: 20),
      children: [
        Padding(
          padding: textInset,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '깊이 $depth',
                style: const TextStyle(
                  fontSize: 56,
                  fontWeight: FontWeight.w700,
                  height: 1,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '현재 스택 깊이 (이 화면은 스택의 $depth번째)',
                style: const TextStyle(fontSize: 15, color: muted),
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        SeedButton(
          label: '화면 더 쌓기 (push) → 깊이 +1',
          size: SeedButtonSize.large,
          onPressed: () {
            if (route.isCurrent) navigator.pushNamed(route.settings.name!);
          },
        ),
        for (final (label, action) in [
          ('pop() — 한 번 → 깊이 -1', () => pop()),
          ('pop(2) — 한 번에 2개 → 깊이 -2', () => pop(batch: true)),
          (
            'pop(); pop(); — 두 번 호출 → 깊이 -2 (stackflow 기본)',
            () => pop(twice: true),
          ),
        ]) ...[
          const SizedBox(height: 12),
          SeedButton(
            label: label,
            size: SeedButtonSize.large,
            variant: SeedButtonVariant.neutralSolid,
            onPressed: action,
          ),
        ],
        const SizedBox(height: 24),
        Padding(
          padding: textInset,
          child: const Text(
            '"화면 더 쌓기"로 4개 이상 쌓은 뒤 각 버튼을 눌러보세요. pop 후 착지한 화면의 "깊이"로 몇 개가 닫혔는지 알 수 있습니다. '
            'pop(2)·pop(); pop();는 모두 2개 닫힙니다(stackflow 기본). '
            '동시 pop·백버튼 연타로 전환이 겹쳐도 화면이 1/3 왼쪽으로 밀리지 않으면 정상입니다.',
            style: TextStyle(fontSize: 13, color: muted, height: 1.6),
          ),
        ),
      ],
    );
  }
}

enum _ImageMode {
  success('정상 이미지'),
  loading('로딩 유지'),
  failure('불러오기 실패');

  const _ImageMode(this.label);
  final String label;
}

class _ImageBehaviorDiagnostic extends StatefulWidget {
  const _ImageBehaviorDiagnostic();

  @override
  State<_ImageBehaviorDiagnostic> createState() =>
      _ImageBehaviorDiagnosticState();
}

class _ImageBehaviorDiagnosticState extends State<_ImageBehaviorDiagnostic> {
  var _held = _FixtureImage();
  final _failed = _FixtureImage(fails: true);
  _ImageMode _mode = _ImageMode.loading;
  bool _stroke = false;
  bool _liked = false;
  bool _fallbackSelected = false;

  Map<String, Widget> get _overlays => {
    'badge': const SeedBadge(label: 'NEW', tone: SeedBadgeTone.brand),
    'icon': const SeedImageFrameIcon(icon: Icon(Icons.eco)),
    'indicator': const SeedImageFrameIndicator(child: Text('+9')),
    'reaction': SeedImageFrameReactionButton(
      semanticsLabel: 'Like',
      pressed: _liked,
      onPressedChange: (value) => setState(() => _liked = value),
    ),
  };

  void _selectMode(_ImageMode mode) {
    if (mode == _mode) return;
    if (_mode == _ImageMode.loading) _held.evict();
    setState(() {
      if (mode == _ImageMode.loading) _held = _FixtureImage();
      _mode = mode;
    });
  }

  @override
  void dispose() {
    _held.evict();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.all(20),
    children: [
      Align(
        alignment: AlignmentDirectional.topStart,
        child: SizedBox(
          width: 300,
          child: SeedImageFrame(
            key: const ValueKey('held-image-frame'),
            imageProvider: switch (_mode) {
              _ImageMode.success => const AssetImage('assets/peng.jpeg'),
              _ImageMode.loading => _held,
              _ImageMode.failure => _failed,
            },
            semanticLabel: 'Held E2E fixture',
            stroke: _stroke,
            fallback: SeedPressable(
              key: const ValueKey('held-image-fallback'),
              semanticsLabel: 'fallback',
              toggled: _fallbackSelected,
              enableScale: false,
              focusRingInside: true,
              onTap: () =>
                  setState(() => _fallbackSelected = !_fallbackSelected),
              child: ColoredBox(
                color: context.seedColor.bg.neutralWeak,
                child: const Center(child: Text('fallback')),
              ),
            ),
          ),
        ),
      ),
      const SizedBox(height: 24),
      Wrap(
        spacing: 12,
        runSpacing: 12,
        children: [
          for (final entry in _overlays.entries)
            SizedBox.square(
              dimension: 120,
              child: SeedImageFrame(
                key: ValueKey('overlay-${entry.key}-frame'),
                imageProvider: const _SolidImage(Color(0xff6ba6ff)),
                semanticLabel: '${entry.key} overlay fixture',
                ratio: SeedImageRatio.square,
                stroke: true,
                overlay: SeedImageFrameFloater(
                  alignment: AlignmentDirectional.bottomEnd,
                  child: Listener(
                    key: ValueKey('overlay-${entry.key}'),
                    behavior: HitTestBehavior.opaque,
                    child: entry.value,
                  ),
                ),
              ),
            ),
        ],
      ),
      const SizedBox(height: 24),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final mode in _ImageMode.values)
            SeedChip(
              label: mode.label,
              checked: _mode == mode,
              onCheckedChange: (_) => _selectMode(mode),
            ),
        ],
      ),
      const SizedBox(height: 12),
      Align(
        alignment: AlignmentDirectional.centerStart,
        child: SeedSwitch(
          label: '프레임 테두리',
          checked: _stroke,
          onCheckedChange: (value) => setState(() => _stroke = value),
        ),
      ),
      const SizedBox(height: 12000),
      const Align(
        alignment: AlignmentDirectional.topStart,
        child: SizedBox(
          width: 300,
          child: SeedImageFrame(
            key: ValueKey('lazy-image-frame'),
            imageProvider: _SolidImage(Color(0xff000000)),
            semanticLabel: 'Lazy E2E fixture',
          ),
        ),
      ),
    ],
  );
}

/// A one-pixel image exercises the normal image stream without network access.
class _SolidImage extends ImageProvider<_SolidImage> {
  const _SolidImage(this.color);
  final Color color;

  @override
  Future<_SolidImage> obtainKey(ImageConfiguration configuration) =>
      SynchronousFuture(this);

  @override
  ImageStreamCompleter loadImage(_SolidImage key, ImageDecoderCallback decode) {
    final recorder = ui.PictureRecorder();
    Canvas(recorder).drawColor(key.color, BlendMode.src);
    final picture = recorder.endRecording();
    final image = picture.toImageSync(1, 1);
    picture.dispose();
    return OneFrameImageStreamCompleter(
      SynchronousFuture(ImageInfo(image: image)),
    );
  }
}

/// Reproduce a pending or failed image stream offline.
class _FixtureImage extends ImageProvider<_FixtureImage> {
  _FixtureImage({this.fails = false});

  final bool fails;

  @override
  Future<_FixtureImage> obtainKey(ImageConfiguration configuration) =>
      SynchronousFuture(this);

  @override
  ImageStreamCompleter loadImage(
    _FixtureImage key,
    ImageDecoderCallback decode,
  ) {
    if (fails) {
      return OneFrameImageStreamCompleter(
        Future<ImageInfo>.error(StateError('Image fixture failed')),
      );
    }
    return MultiFrameImageStreamCompleter(
      codec: Completer<ui.Codec>().future,
      scale: 1,
      chunkEvents: Stream.value(
        const ImageChunkEvent(cumulativeBytesLoaded: 1, expectedTotalBytes: 2),
      ),
    );
  }
}
