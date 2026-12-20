// Flutter adaptation of SEED Design Stackflow's ActivityIacvt*.tsx and
// IacvtProbe.tsx (Apache-2.0, Copyright 2025 주식회사 당근마켓).
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';
import 'package:seed_design/seed_design.dart';

import 'iacvt_probe_stub.dart'
    if (dart.library.js_interop) 'iacvt_probe_web.dart';

Widget? buildIacvtPage(String activity) => switch (activity) {
  'ActivityIacvtLeak' => const _Page(
    'WebKit 241433 상속 누수 검증',
    '부모만 값을 지정했을 때 자식의 --seed-* 변수가 기본값으로 돌아오는지 확인합니다. 구형 WebKit에서 부모 값이 남으면 LEAK입니다.',
    _leaks,
  ),
  'ActivityIacvtMargin' => const _Page(
    'margin / bleed 누수',
    '부모의 margin이 자식에게 새거나 bleed를 무력화하는지 확인합니다. 현재 React는 bleed를 음수 margin으로도 지정합니다.',
    _margins,
  ),
  'ActivityIacvtExperiment' => const _Page(
    '가설 검증',
    '.seed-box와 격리된 체인입니다. 조상의 --mv를 리셋한 뒤 margin-top을 읽습니다. 모던 브라우저에서는 앞 세 항목이 빈값 / 0px이어야 합니다.',
    _experiments,
  ),
  'ActivityIacvtOverlay' => const _Page(
    '오버레이 리셋 누수 검증',
    '오버레이를 열어 BottomSheet body와 HelpBubble content가 조상의 크기 변수를 상속하는지 확인합니다.',
    _overlays,
  ),
  'ActivityIacvtSidePanel' => const _Page(
    'SidePanel 너비 검증',
    'sm-는 뷰포트의 80%, md+는 크기 토큰(480/720/960px)을 사용하며 기본 최대 너비는 뷰포트의 80%입니다. 패널에서 실측 너비와 기대값을 비교하세요.',
    _panel,
  ),
  _ => null,
};

const _webOnly = '웹 전용 · 브라우저 CSS 측정 불가';
const _mono = TextStyle(fontFamily: 'monospace', fontSize: 12, height: 1.6);
const _blue = Color(0xff1f6feb);

class _Page extends StatelessWidget {
  const _Page(this.title, this.note, this.cases);
  final String title, note;
  final List<Widget> Function() cases;
  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    padding: const EdgeInsets.all(16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        _card([
          _heading(
            '$title (현재 breakpoint: ${SeedBreakpoint.of(context).name})',
            14,
          ),
          Text(note),
          const Text(
            kIsWeb
                ? '브라우저 CSS 진단 · 별도 DOM에서 측정합니다. Flutter 위젯에는 이 CSS가 적용되지 않습니다.'
                : _webOnly,
            style: _mono,
          ),
        ]),
        ...cases(),
      ],
    ),
  );
}

Widget _heading(String text, [double size = 18]) => Text(
  text,
  style: TextStyle(fontWeight: FontWeight.bold, fontSize: size),
);

Widget _card(List<Widget> children, {bool ancestor = false}) => Container(
  padding: const EdgeInsets.all(12),
  decoration: BoxDecoration(
    color: ancestor ? const Color(0xfffff7d6) : const Color(0x10808080),
    border: ancestor ? Border.all(color: const Color(0xffd9a400)) : null,
    borderRadius: BorderRadius.circular(8),
  ),
  child: Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 8,
    mainAxisSize: MainAxisSize.min,
    children: children,
  ),
);

Widget _reading(
  Map<String, String> values,
  String property,
  String expected, {
  bool overlay = false,
}) {
  final value = values[property];
  final pending = value == null || value.isEmpty;
  final ok = value == expected;
  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: 4,
    children: [
      Text(
        overlay
            ? '$property: ${value ?? '…'} (기대 $expected)'
            : 'computed $property: ${value ?? '…'}',
        style: _mono,
      ),
      if (!overlay) Text('기대값(fix 적용): $expected', style: _mono),
      if (!kIsWeb)
        const Text(_webOnly, style: _mono)
      else if (pending)
        Text(overlay && values.isEmpty ? '열면 측정합니다' : '측정값 없음', style: _mono)
      else
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            color: ok ? const Color(0xffe7f6ec) : const Color(0xfffdecec),
            borderRadius: BorderRadius.circular(4),
          ),
          child: Text(
            ok ? 'OK — 기대값' : 'LEAK — 구형 WebKit 상속 버그',
            style: TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 12,
              color: ok ? const Color(0xff137333) : const Color(0xffb42318),
            ),
          ),
        ),
    ],
  );
}

Widget _item(String label) => Container(
  padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 8),
  decoration: BoxDecoration(
    color: _blue,
    borderRadius: BorderRadius.circular(4),
  ),
  child: Text(label, style: _mono.copyWith(color: Colors.white)),
);

Widget _leak(
  String id,
  String parent,
  String expected, {
  String? title,
  double? width,
  double? height,
}) {
  final property = switch (id) {
    'grid columns' => '--seed-grid-columns',
    'grid rows' => '--seed-grid-rows',
    'skeleton' => '--seed-box-width',
    'pair' => '--seed-box-gap',
    _ => '--seed-box-$id',
  };
  final values = readIacvtProbe(id);
  final preview = switch (id) {
    'gap' => Wrap(
      spacing: values[property] == '48px' ? 48 : 0,
      children: [_item('A'), _item('B')],
    ),
    'flex-direction' => Wrap(
      direction: values[property] == 'column' ? Axis.vertical : Axis.horizontal,
      spacing: 8,
      children: [_item('1'), _item('2')],
    ),
    'grid columns' || 'grid rows' => Column(
      spacing: 6,
      children: [_item('a'), _item('b'), if (id == 'grid columns') _item('c')],
    ),
    'pair' => SeedResponsivePair(
      gap: values[property] == '80px' ? 80 : 0,
      children: [_item('left'), _item('right')],
    ),
    // A static preview keeps the diagnostic page idle between measurements.
    'skeleton' => const TickerMode(
      enabled: false,
      child: SeedSkeleton(height: 24),
    ),
    'max-height' => _item('한 줄\n두 줄\n세 줄'),
    'max-width' => _item('자식의 max-width는 none이어야 한다'),
    _ => _item('자식'),
  };
  return _card([
    _heading(title ?? id, 15),
    Text('부모 $parent · 자식은 해당 속성 미지정 → $expected'),
    Align(
      alignment: Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          minHeight: height ?? 0,
          maxWidth: width ?? double.infinity,
        ),
        child: _card([
          if (id == 'skeleton')
            preview
          else
            Align(alignment: Alignment.centerLeft, child: preview),
        ], ancestor: true),
      ),
    ),
    _reading(values, property, expected),
  ]);
}

List<Widget> _leaks() => [
  _heading('Box — 크기'),
  _leak('width', 'width=320px', 'auto', width: 320),
  _leak('height', 'height=160px', 'auto', height: 160),
  _leak('min-width', 'minWidth=260px', 'auto'),
  _leak('max-width', 'maxWidth=120px', 'none', width: 120),
  _leak('min-height', 'minHeight=140px', 'auto', height: 140),
  _leak('max-height', 'maxHeight=40px', 'none'),
  _heading('Flex — gap · flex-direction'),
  _leak('gap', 'Flex gap=48px', '0px'),
  _leak('flex-direction', 'Flex flexDirection=column', 'row'),
  _heading('Grid — columns · rows'),
  _leak('grid columns', 'Grid columns=3', 'none'),
  _leak('grid rows', 'Grid rows=2', 'none'),
  _heading('Tier 1 컴포넌트 — Skeleton · ResponsivePair'),
  _leak(
    'skeleton',
    'Box width=320px',
    'auto',
    title: 'Skeleton (width 리셋)',
    width: 320,
  ),
  _leak('pair', 'Flex gap=80px', '0px', title: 'ResponsivePair (gap 상속)'),
];

Widget _marginCase(
  String id,
  String title,
  String parent, {
  bool bleed = false,
}) {
  final values = readIacvtProbe(id);
  return _card([
    _heading(title, 15),
    _card([
      Text('부모($parent)', style: _mono.copyWith(color: Colors.black)),
      _shifted(values, bleed ? '자식(bleedTop=16px)' : '자식(margin 미지정)'),
    ], ancestor: true),
    _reading(values, 'margin-top', bleed ? '-16px' : '0px'),
  ]);
}

Widget _shifted(Map<String, String> values, String label) {
  final margin =
      double.tryParse(values['margin-top']?.replaceFirst('px', '') ?? '') ?? 0;
  return Padding(
    padding: EdgeInsets.only(top: 16.0 + margin.clamp(-16, 24)),
    child: _item(label),
  );
}

List<Widget> _margins() => [
  _heading('1. 부모 margin 상속 (plain 자식)'),
  _marginCase('plain', 'margin-top 상속', 'm=24px'),
  _heading('2. bleed 무력화 (fallback 미발동)'),
  _marginCase(
    'childBleed',
    'bleedTop=16px → margin-top -16px',
    'm=20px',
    bleed: true,
  ),
  _heading('3. 조상 margin 없음 (control — 항상 OK)'),
  _marginCase(
    'noMargin',
    'bleedTop=16px, 조상 margin 없음',
    'margin 없음',
    bleed: true,
  ),
  _heading('4. bleed Box의 plain 자식 (Part 1이 Part 2를 가두는지)'),
  _marginCase('parentBleed', '부모 bleed=16px · 자식 margin 미지정', 'bleed=16px'),
];

Widget _experiment(String id, String title, String old) {
  final values = readIacvtProbe(id);
  final mv = values['--mv'];
  return _card([
    _heading(title, 14),
    _shifted(values, 'probe'),
    if (!kIsWeb)
      const Text(_webOnly, style: _mono)
    else ...[
      Text(
        '--mv: ${mv == '' ? '(guaranteed-invalid / 빈값)' : mv ?? '…'}',
        style: _mono,
      ),
      Text('resolved margin-top: ${values['margin-top'] ?? '…'}', style: _mono),
    ],
    Text('구형 WebKit 기대: $old', style: _mono),
  ]);
}

List<Widget> _experiments() => [
  DefaultTextStyle.merge(
    style: const TextStyle(color: Colors.black),
    child: _card([
      const Text('조상: --mv = 24px', style: _mono),
      _experiment(
        'control',
        '대조군 — var(--undef)',
        'LEAK: --mv=24px, margin-top=24px (재현 확인용)',
      ),
      _experiment(
        'fix1',
        '가설 1 — var(--undef, initial) (1-hop)',
        '성립 시: --mv 빈값, margin-top=0px',
      ),
      _experiment(
        'fix2',
        '가설 2 — 다단 체인, 각 hop에 , initial (multi-hop)',
        '성립 시: --mv 빈값, margin-top=0px (fallback 합성 확인)',
      ),
      _experiment(
        'bleed',
        '판별 — 소비자 fallback을 calc(-16px)로 (bleed 흉내)',
        '-16px → bleed 생존 · 0px → fallback 건너뜀 · 24px → leak',
      ),
    ], ancestor: true),
  ),
  const Text(
    '대조군이 24px이고 두 가설이 0px이면 상속을 막은 것입니다. 마지막 probe에서 -16px이 나와야 bleed fallback도 유지됩니다.',
  ),
];

List<Widget> _overlays() => [
  _heading('BottomSheet — body height 리셋'),
  const Text(
    '조상이 height=480px · min-height=400px · max-height=120px를 지정. 시트를 열면 body는 auto/auto/none으로 리셋돼야 합니다.',
  ),
  Align(
    alignment: Alignment.centerLeft,
    child: Builder(
      builder: (context) => SeedButton(
        label: '바텀시트 열기',
        variant: SeedButtonVariant.neutralWeak,
        onPressed: () => showSeedBottomSheet<void>(
          context: context,
          child: SeedBottomSheet(
            title: 'BottomSheet IACVT',
            content: Builder(
              builder: (context) {
                MediaQuery.sizeOf(context);
                final values = readIacvtProbe('sheet');
                return _card([
                  _heading('.seed-bottom-sheet__body 리셋 검증', 13),
                  if (kIsWeb) const Text('별도 DOM의 브라우저 CSS 측정값', style: _mono),
                  for (final name in ['height', 'min-height', 'max-height'])
                    _reading(
                      values,
                      '--seed-box-$name',
                      name == 'max-height' ? 'none' : 'auto',
                      overlay: true,
                    ),
                ]);
              },
            ),
          ),
        ),
      ),
    ),
  ),
  _heading('HelpBubble — content max-width 리셋'),
  const Text('조상이 max-width=120px를 지정. 말풍선의 content는 기본값인 280px로 리셋돼야 합니다.'),
  const _Bubble(),
];

class _Bubble extends StatelessWidget {
  const _Bubble();

  @override
  Widget build(BuildContext context) {
    MediaQuery.sizeOf(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: SeedHelpBubbleTrigger(
            title: 'HelpBubble IACVT',
            description: '이 말풍선의 content는 부모가 지정한 max-width를 상속하지 않고 recipe 기본값인 280px로 리셋되어야 한다. 구형 WebKit에서 fix가 없으면 120px를 물려받아 이 문장이 좁게 잘린다.',
            closeOnInteractOutside: false,
            triggerBuilder: (context, open, toggle) => SeedButton(
              label: '말풍선 열기',
              variant: SeedButtonVariant.neutralWeak,
              onPressed: toggle,
            ),
          ),
        ),
        _card([
          _heading('.seed-help-bubble__content 리셋 검증', 13),
          _reading(
            readIacvtProbe('bubble'),
            '--seed-box-max-width',
            '280px',
            overlay: true,
          ),
        ]),
      ],
    );
  }
}

List<Widget> _panel() => [const _PanelControls()];

class _PanelControls extends StatefulWidget {
  const _PanelControls();
  @override
  State<_PanelControls> createState() => _PanelControlsState();
}

class _PanelControlsState extends State<_PanelControls> {
  SeedSidePanelSize size = SeedSidePanelSize.medium;
  bool right = true, widthOverride = false, maxOverride = false;

  Widget _control(
    String label,
    bool active,
    VoidCallback tap, {
    bool toggle = true,
  }) => Semantics(
    selected: toggle ? active : null,
    child: OutlinedButton(
      style: OutlinedButton.styleFrom(
        backgroundColor: active ? _blue : Colors.white,
        foregroundColor: active ? Colors.white : const Color(0xff3a424c),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
      onPressed: tap,
      child: Text(label),
    ),
  );

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: 8,
    children: [
      _heading('Size', 13),
      Wrap(
        spacing: 8,
        children: [
          for (final s in SeedSidePanelSize.values)
            _control(s.name, size == s, () => setState(() => size = s)),
        ],
      ),
      _heading('Direction', 13),
      Wrap(
        spacing: 8,
        children: [
          for (final r in [false, true])
            _control(
              r ? 'right' : 'left',
              right == r,
              () => setState(() => right = r),
            ),
        ],
      ),
      _heading('Override', 13),
      Wrap(
        spacing: 8,
        children: [
          _control(
            'width=500px',
            widthOverride,
            () => setState(() => widthOverride = !widthOverride),
          ),
          _control(
            'maxWidth=200px',
            maxOverride,
            () => setState(() => maxOverride = !maxOverride),
          ),
        ],
      ),
      _control('패널 열기', true, _open, toggle: false),
    ],
  );

  void _open() {
    showSeedSidePanel<void>(
      context: context,
      title: 'SidePanel IACVT',
      size: size,
      fromRight: right,
      width: widthOverride ? 500 : null,
      maxWidth: maxOverride ? 200 : null,
      // The scroll body's tight cross-axis constraint now spans the content.
      bodyPadding: EdgeInsets.zero,
      body: LayoutBuilder(
        builder: (context, constraints) {
          final vw = MediaQuery.sizeOf(context).width;
          final measured = constraints.maxWidth;
          final pixels = measured == measured.roundToDouble()
              ? measured.toStringAsFixed(0)
              : measured.toStringAsFixed(2);
          final md = vw >= 768;
          // Compare against the upstream tokens independently of Flutter presets.
          final token = switch (size) {
            SeedSidePanelSize.small => 480,
            SeedSidePanelSize.medium => 720,
            SeedSidePanelSize.large => 960,
          };
          final desired = widthOverride
              ? 500.0
              : md
              ? token.toDouble()
              : vw * .8;
          final expected = math
              .min(desired, maxOverride ? 200 : vw * .8)
              .round();
          final css = readIacvtProbe(
            'panel',
            panelSize: token,
            fromRight: right,
            widthOverride: widthOverride,
            maxWidthOverride: maxOverride,
          );
          return Padding(
            padding: const EdgeInsets.all(12),
            child: DefaultTextStyle.merge(
              style: _mono,
              child: _card([
                Text('viewport: ${vw.round()}px (${md ? 'md+' : 'sm-'})'),
                Text('size: ${size.name} (token ${token}px)'),
                Text(
                  'override — width: ${widthOverride ? '500px' : '없음'} · maxWidth: ${maxOverride ? '200px' : '없음'}',
                ),
                const Text('Flutter 패널 실측'),
                Text('computed content width: ${pixels}px'),
                Text('기대값(fix 적용): ≈ ${expected}px'),
                Text(
                  kIsWeb
                      ? '별도 DOM CSS (viewport ${css['viewport']}): ${css['width'] ?? '측정 불가'}'
                      : _webOnly,
                ),
              ]),
            ),
          );
        },
      ),
      footer: Builder(
        builder: (context) => Align(
          alignment: Alignment.centerRight,
          child: _control(
            '닫기',
            false,
            () => Navigator.of(context).pop(),
            toggle: false,
          ),
        ),
      ),
    );
  }
}
