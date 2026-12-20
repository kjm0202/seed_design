// Adapted for isolated inline probes from SEED Design (Apache-2.0),
// Copyright 2025 주식회사 당근마켓. See packages/css/{base,recipes/*}.css
// and examples/stackflow-spa/src/activities/ActivityIacvt*.tsx.
import 'dart:js_interop';

import 'package:seed_design/seed_design.dart' show SeedBreakpoint;

@JS('document')
external _Document get _document;
@JS('window.innerWidth')
external int get _viewport;
@JS('window.getComputedStyle')
external _Style _computed(_Element element);

extension type _Document(JSObject _) implements JSObject {
  external _Element? get body;
  external _Element createElement(String tag);
}

extension type _Element(JSObject _) implements JSObject {
  external void appendChild(_Element element);
  external void setAttribute(String name, String value);
  external void remove();
}

extension type _Style(JSObject _) implements JSObject {
  external String getPropertyValue(String property);
}

// Inline the active media-query branch, preserving every var() hop.
String _chain(String name, String base) {
  final active = SeedBreakpoint.fromWidth(_viewport.toDouble()).name;
  return '''
$name-base:$base;
$name-sm:var($name-base, initial);
$name-md:var($name-sm, initial);
$name-lg:var($name-md, initial);
$name-xl:var($name-lg, initial);
$name:var($name-$active, initial);
''';
}

Map<String, String> _measure(
  String ancestor,
  String child,
  List<String> properties,
) {
  final body = _document.body;
  if (body == null) return const {};
  final root = _document.createElement('div');
  final target = _document.createElement('div');
  try {
    root.setAttribute(
      'style',
      'all:initial;position:fixed;top:0;left:0;width:100vw;visibility:hidden;pointer-events:none;--iacvt-fixture:attached;$ancestor',
    );
    target.setAttribute(
      'style',
      'all:initial;display:block;visibility:hidden;--iacvt-target:ready;$child',
    );
    root.appendChild(target);
    body.appendChild(root);
    final style = _computed(target);
    // A blocked inline style must not turn the default 0px margin into an OK.
    if (style.getPropertyValue('--iacvt-fixture').trim() != 'attached' ||
        style.getPropertyValue('--iacvt-target').trim() != 'ready') {
      return const {};
    }
    return {
      for (final property in properties)
        property: style.getPropertyValue(property).trim(),
    };
  } finally {
    root.remove();
  }
}

// styled.tsx writes both bleed and a real negative leaf margin. The standalone
// experiment below deliberately tests the consumer fallback without that fix.
String _margin({String margin = 'initial', bool bleed = false}) => [
  _chain('--seed-box-margin', margin),
  _chain('--seed-box-margin-y', 'var(--seed-box-margin, initial)'),
  _chain(
    '--seed-box-margin-top',
    bleed ? 'calc(16px * -1)' : 'var(--seed-box-margin-y, initial)',
  ),
  _chain('--seed-box-bleed-top', bleed ? '16px' : '0px'),
  'margin-top:var(--seed-box-margin-top, calc(var(--seed-box-bleed-top) * -1));',
].join();

const _experiments = {
  'control': '--mv:var(--iacvt-undef);',
  'fix1': '--mv:var(--iacvt-undef, initial);',
  'fix2':
      '--mv-a:initial;--mv-b:var(--mv-a, initial);--mv:var(--mv-b, initial);',
  'bleed': '--bleed:16px;--mv:var(--iacvt-undef, initial);',
};

// Parent inputs and recipe defaults are independent of the UI's assertions.
const _resets = {
  'width': ('--seed-box-width', '320px', 'auto'),
  'height': ('--seed-box-height', '160px', 'auto'),
  'min-width': ('--seed-box-min-width', '260px', 'auto'),
  'max-width': ('--seed-box-max-width', '120px', 'none'),
  'min-height': ('--seed-box-min-height', '140px', 'auto'),
  'max-height': ('--seed-box-max-height', '40px', 'none'),
  'gap': ('--seed-box-gap', '48px', '0px'),
  'flex-direction': ('--seed-box-flex-direction', 'column', 'row'),
  'grid columns': ('--seed-grid-columns', 'repeat(3, minmax(0, 1fr))', 'none'),
  'grid rows': ('--seed-grid-rows', 'repeat(2, minmax(0, 1fr))', 'none'),
  'skeleton': ('--seed-box-width', '320px', 'auto'),
  'pair': ('--seed-box-gap', '80px', '0px'),
};

Map<String, String> readIacvtProbe(
  String probe, {
  int panelSize = 720,
  bool fromRight = true,
  bool widthOverride = false,
  bool maxWidthOverride = false,
}) {
  if (_resets[probe] case (final name, final parent, final base)) {
    return _measure(_chain(name, parent), _chain(name, base), [name]);
  }
  if (_experiments[probe] case final css?) {
    final fallback = probe == 'bleed' ? 'calc(var(--bleed) * -1)' : '0px';
    return _measure(
      '--iacvt-undef:initial;--mv:24px;',
      '${css}margin-top:var(--mv, $fallback);',
      ['--mv', 'margin-top'],
    );
  }
  switch (probe) {
    case 'plain':
    case 'childBleed':
    case 'noMargin':
    case 'parentBleed':
      return _measure(
        _margin(
          margin: switch (probe) {
            'plain' => '24px',
            'childBleed' => '20px',
            _ => 'initial',
          },
          bleed: probe == 'parentBleed',
        ),
        _margin(bleed: probe == 'childBleed' || probe == 'noMargin'),
        ['margin-top'],
      );
    case 'sheet':
      return _measure(
        '--seed-box-height:480px;--seed-box-min-height:400px;--seed-box-max-height:120px;',
        _chain('--seed-box-height', 'auto') +
            _chain('--seed-box-min-height', 'auto') +
            _chain('--seed-box-max-height', 'none'),
        ['--seed-box-height', '--seed-box-min-height', '--seed-box-max-height'],
      );
    case 'bubble':
      return _measure(
        '--seed-box-max-width:120px;',
        _chain('--seed-box-max-width', '280px'),
        ['--seed-box-max-width'],
      );
    case 'panel':
      const safe = 'var(--seed-safe-area-left) - var(--seed-safe-area-right)';
      final edge = fromRight ? 'right' : 'left';
      final desired = _viewport >= 768
          ? 'var(--side-panel-size-width)'
          : 'calc(0.8 * (100vw - $safe))';
      return {
        'viewport': '${_viewport}px',
        ..._measure(
          '--seed-safe-area-left:env(safe-area-inset-left, 0px);--seed-safe-area-right:env(safe-area-inset-right, 0px);'
              '--seed-box-width:auto;--seed-box-max-width:none;',
          'box-sizing:border-box;position:absolute;--side-panel-size-width:${panelSize}px;--side-panel-default-width:$desired;'
              '${_chain('--seed-box-width', widthOverride ? '500px' : 'var(--side-panel-default-width)')}'
              '${_chain('--seed-box-max-width', maxWidthOverride ? '200px' : 'calc(0.8 * (100% - $safe))')}'
              'width:calc(var(--seed-box-width) + var(--seed-safe-area-$edge));'
              'max-width:calc(var(--seed-box-max-width) + var(--seed-safe-area-$edge));',
          ['width'],
        ),
      };
    default:
      return const {};
  }
}
