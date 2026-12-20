import 'package:material_ui/material_ui.dart';
import 'package:seed_design/seed_design.dart';

/// Rendering samples linked by the upstream Stackflow diagnostic routes.
Widget? buildRenderingExample(String activity) => switch (activity) {
  'ActivityCodegenTest' => const _BakeryCard(),
  'ActivityMixedVersionTest' => const _MixedTokenVersions(),
  'ActivityPerfCheck' => const _PerformanceCheck(),
  _ => null,
};

class _BakeryCard extends StatelessWidget {
  const _BakeryCard();

  @override
  Widget build(BuildContext context) {
    final typography = context.seedTypography;
    final fg = context.seedColor.fg;
    return SingleChildScrollView(
      padding: const EdgeInsets.all(SeedSpacingX.globalGutter),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SeedAvatar(
            size: SeedAvatarSize.size42,
            placeholder: ColoredBox(
              color: Color(0xffdddddd),
              child: Center(
                child: ExcludeSemantics(
                  child: Text(
                    '42 × 42',
                    style: TextStyle(color: Color(0xff888888), fontSize: 8),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: SeedDimension.x2_5),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: SeedDimension.x0_5,
              children: [
                Text(
                  '큐리오 베이커리',
                  style: typography.t5Bold.copyWith(color: fg.neutral),
                ),
                Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: SeedDimension.x1,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      spacing: SeedDimension.x0_5,
                      children: [
                        Icon(
                          Icons.star_rounded,
                          size: SeedDimension.x3_5,
                          color: fg.brand,
                        ),
                        Text(
                          '4.2',
                          style: typography.t3Bold.copyWith(color: fg.neutral),
                        ),
                      ],
                    ),
                    Text(
                      '⸱ 후기 320',
                      style: typography.t3Regular.copyWith(color: fg.neutral),
                    ),
                  ],
                ),
                Text(
                  '서초동 ⸱ 단골 1,234',
                  style: typography.t3Regular.copyWith(color: fg.neutralSubtle),
                ),
              ],
            ),
          ),
          const SizedBox(width: SeedSpacingY.componentDefault),
          const SeedToggleButton(
            label: '단골맺기',
            size: SeedToggleButtonSize.xsmall,
            prefixIcon: Icon(Icons.add),
          ),
        ],
      ),
    );
  }
}

class _MixedTokenVersions extends StatelessWidget {
  const _MixedTokenVersions();

  @override
  Widget build(BuildContext context) {
    final colors = context.seedColor;
    final dark = colors.isDark;
    // The first three swatches are the legacy primary, paper-default and
    // blue-200 values. The next three resolve the current SEED tokens.
    final swatches = [
      dark ? const Color(0xffff6e1d) : const Color(0xffff6f0f),
      dark ? const Color(0xff16171b) : const Color(0xffffffff),
      dark ? const Color(0xff065d8f) : const Color(0xffb9e3fa),
      colors.bg.brandSolid,
      colors.bg.layerDefault,
      dark ? SeedPalette.blue200Dark : SeedPalette.blue200Light,
    ];
    return SingleChildScrollView(
      child: Column(
        spacing: SeedDimension.x2,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final color in swatches)
            SeedBox(height: SeedDimension.x8, color: color),
        ],
      ),
    );
  }
}

enum _RenderMode { box, div, utility }

class _PerformanceCheck extends StatefulWidget {
  const _PerformanceCheck();

  @override
  State<_PerformanceCheck> createState() => _PerformanceCheckState();
}

class _PerformanceCheckState extends State<_PerformanceCheck> {
  _RenderMode? _mode;

  Widget _button(String label, _RenderMode? mode) =>
      SeedButton(label: label, onPressed: () => setState(() => _mode = mode));

  @override
  Widget build(BuildContext context) {
    final brand = context.seedColor.bg.brandSolid;
    // Mount every element together, as in ActivityPerfCheck. A lazy grid
    // would only construct the visible rows and change the workload.
    final tile = switch (_mode) {
      _RenderMode.box => SeedBox(width: 50, height: 50, color: brand),
      _RenderMode.div => Container(
        width: 50,
        height: 50,
        color: const Color(0xffff0000),
      ),
      _RenderMode.utility => SizedBox.square(
        dimension: 50,
        child: ColoredBox(color: brand),
      ),
      null => null,
    };
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            children: [
              _button('Reset', null),
              _button('Box', _RenderMode.box),
              _button('Div', _RenderMode.div),
              _button('Utility', _RenderMode.utility),
            ],
          ),
          if (tile != null)
            Wrap(
              spacing: SeedDimension.x2,
              runSpacing: SeedDimension.x2,
              children: List.filled(5000, tile),
            ),
        ],
      ),
    );
  }
}
