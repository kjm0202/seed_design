import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show SynchronousFuture;
import 'package:material_ui/material_ui.dart';
import 'package:seed_design/seed_design.dart';

import 'spa_routes.dart';

Widget? buildDiagnosticPage(String activity) => switch (activity) {
  'ActivityAnimateFalseTest' => const _StackDiagnostic(animateFalse: true),
  'ActivityPopTest' => const _StackDiagnostic(animateFalse: false),
  'ActivityE2EImageBehavior' => const _ImageBehaviorDiagnostic(),
  _ => null,
};

class _StackDiagnostic extends StatefulWidget {
  const _StackDiagnostic({required this.animateFalse});
  final bool animateFalse;

  @override
  State<_StackDiagnostic> createState() => _StackDiagnosticState();
}

class _StackDiagnosticState extends State<_StackDiagnostic> {
  late final _depth =
      Navigator.of(context).widget.observers
          .whereType<SpaGestureObserver>()
          .single
          .activityIndex +
      1;

  @override
  Widget build(BuildContext context) {
    final navigator = Navigator.of(context);
    final route = ModalRoute.of(context)!;
    final animateFalse = widget.animateFalse;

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
        if (animateFalse)
          const SizedBox(
            width: double.infinity,
            height: 8,
            child: ColoredBox(color: SeedPalette.carrot600Light),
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
                      Text('깊이 $_depth', style: context.seedTypography.t8Bold),
                      if (animateFalse)
                        const Text('돌아온 화면에서 위 띠가 양쪽 끝까지 닿는지 확인하세요.'),
                      SeedButton(label: 'Push (애니메이션)', onPressed: push),
                      if (animateFalse)
                        SeedButton(
                          label: 'Push (애니메이션 없음)',
                          onPressed: () => push(animate: false),
                        ),
                      SeedButton(
                        label: 'Pop (애니메이션)',
                        onPressed: route.isFirst ? null : pop,
                      ),
                      if (animateFalse)
                        SeedButton(
                          label: 'Pop (애니메이션 없음)',
                          onPressed: route.isFirst
                              ? null
                              : () => pop(animate: false),
                        )
                      else
                        SeedButton(
                          label: '같은 화면에서 Pop 두 번 요청',
                          onPressed: route.isFirst
                              ? null
                              : () {
                                  pop();
                                  pop();
                                },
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
  bool _stroke = true;
  bool _fallbackSelected = false;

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
            key: ValueKey(_mode),
            imageProvider: switch (_mode) {
              _ImageMode.success => const AssetImage('assets/peng.jpeg'),
              _ImageMode.loading => _held,
              _ImageMode.failure => _failed,
            },
            semanticLabel: '펭귄 샘플 이미지',
            stroke: _stroke,
            badge: '샘플',
            loading: const Center(child: Text('이미지 로딩 중')),
            fallback: Center(
              child: SeedButton(
                label: _fallbackSelected ? '대체 이미지 선택됨' : '대체 이미지',
                onPressed: () =>
                    setState(() => _fallbackSelected = !_fallbackSelected),
              ),
            ),
          ),
        ),
      ),
      const SizedBox(height: 16),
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
    ],
  );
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
