import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform;
import 'package:flutter/semantics.dart' show SemanticsValidationResult;
import 'package:file_selector/file_selector.dart';
import 'package:desktop_drop/desktop_drop.dart';
import 'package:mime/mime.dart';
import 'package:seed_design/seed_design.dart';

import 'showcase_grid.dart';
import 'spa_routes.dart' show spaIsRootRoute;
import 'spa_types.dart';

/// Returns the body for a form activity. The SPA shell owns its navigation bar.
Widget? buildFormsPage(
  String activity,
  BuildContext context, {
  required SpaNavigate navigate,
  required VoidCallback goBack,
  Object? arguments,
}) {
  switch (activity) {
    case 'ActivitySwitch':
    case 'ActivityCheckbox':
    case 'ActivityRadioGroup':
      return _AnalyzerPage(key: ValueKey(activity), activity: activity);
    case 'ActivityQuantityPicker':
      return const _QuantityPage();
    case 'ActivitySegmentedControl':
      return const _SegmentsPage();
    case 'ActivitySelect':
      return const _SelectPage();
    case 'ActivityTimePicker':
      return const _TimePage();
    case 'ActivityWheelPicker':
      // The official ActivityWheelPicker is a sheet-only activity, not a
      // page with an AppBar behind its scrim. Keep the previous route visible.
      return SpaOwnScaffold(child: _WheelPage(goBack: goBack));
    case 'ActivityAttachmentField':
      return const _AttachmentPage(display: false);
    case 'ActivityAttachmentDisplayField':
      return const _AttachmentPage(display: true);
    case 'ActivityForm':
      return const _FormPage();
    case 'ActivityE2ETextareaAutoresizeScroll':
      return const _E2ETextareaAutoresizeScrollPage();
    default:
      return null;
  }
}

/// Official E2E textarea fixture: a 40-line uncontrolled defaultValue, an
/// auto-resizing textarea, and the submit action inside the same scroll view.
class _E2ETextareaAutoresizeScrollPage extends StatelessWidget {
  const _E2ETextareaAutoresizeScrollPage();

  static final String _longValue = List.generate(
    40,
    (index) => '${index + 1}번째 줄',
  ).join('\n');

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    // Include the padding in the scroll child's semantics bounds. Otherwise
    // Web can clamp the old scroll offset to the button's bottom edge when
    // a long selection is replaced, leaving its hit target below its paint.
    child: Semantics(
      container: true,
      explicitChildNodes: true,
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SeedTextField.textarea(label: '본문', defaultValue: _longValue),
            const SizedBox(height: SeedDimension.x4),
            SeedButton(
              label: '게시',
              size: SeedButtonSize.large,
              variant: SeedButtonVariant.neutralSolid,
              isFullWidth: true,
              onPressed: () {},
            ),
          ],
        ),
      ),
    ),
  );
}

Widget _scroll(
  List<Widget> children, {
  double itemSpacing = 24,
  double verticalPadding = 20,
  bool bottomScrollFog = false,
  Widget? header,
}) {
  final contents = Padding(
    padding: EdgeInsets.symmetric(horizontal: 16, vertical: verticalPadding),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: itemSpacing,
      children: children,
    ),
  );
  final scroll = SingleChildScrollView(
    child: header == null
        ? contents
        : Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [header, contents],
          ),
  );
  return bottomScrollFog
      ? SeedScrollFogMask(
          placement: const {SeedScrollFogPlacement.bottom},
          child: scroll,
        )
      : scroll;
}

Widget _section(String title, String description, Widget content) => Builder(
  builder: (context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(title, style: context.seedTypography.t4Bold),
      const SizedBox(height: 2),
      Text(
        description,
        // The official fg.neutralWeak token no longer exists: it inherits.
        style: context.seedTypography.t5Regular,
      ),
      const SizedBox(height: 8),
      content,
    ],
  ),
);

Widget _wrap(List<Widget> children) => Wrap(
  spacing: 12,
  runSpacing: 12,
  crossAxisAlignment: WrapCrossAlignment.center,
  children: children,
);

const _switchLabel = '새로운 메시지가 도착할 때마다 푸시 알림을 받을 수 있습니다. 언제든지 변경할 수 있어요.';
const _checkboxLabel = '개인정보 처리방침과 서비스 이용약관을 읽고 이해했으며, 이에 동의합니다.';
const _radioLabels = [
  '이메일로 알림 받기 — 업데이트와 프로모션 소식을 이메일로 받아보세요. 수신 거부는 언제든 가능합니다.',
  '문자 메시지로 알림 받기 — 긴급한 알림과 인증 코드를 문자로 받아보세요. 통신사 요금이 부과될 수 있습니다.',
  '푸시 알림으로 받기 — 앱 푸시 알림을 통해 실시간으로 소식을 받아보세요. 기기 설정에서 관리 가능합니다.',
];

class _AnalyzerPage extends StatefulWidget {
  const _AnalyzerPage({super.key, required this.activity});
  final String activity;
  @override
  State<_AnalyzerPage> createState() => _AnalyzerPageState();
}

class _AnalyzerPageState extends State<_AnalyzerPage> {
  static const _gridLabel = '그리드 표시';

  late final Map<String, List<String>> variantsMap;
  late final Map<String, String> selections;

  @override
  void initState() {
    super.initState();
    final isSwitch = widget.activity == 'ActivitySwitch';
    final isCheckbox = widget.activity == 'ActivityCheckbox';
    variantsMap = {
      'size': isSwitch ? ['16', '24', '32'] : ['large', 'medium'],
      if (!isSwitch) 'weight': ['regular', 'bold'],
      'tone': ['neutral', 'brand'],
      if (isSwitch || isCheckbox) 'checked': ['false', 'true'],
      'disabled': ['false', 'true'],
    };
    selections = {
      'size': isSwitch ? '32' : 'medium',
      if (!isSwitch) 'weight': 'regular',
      'tone': 'brand',
      if (isSwitch || isCheckbox) 'checked': 'false',
      'disabled': 'false',
    };
  }

  /// Matches the Cartesian product in React's getVariantCombination().
  List<Map<String, String>> get combinations {
    var result = <Map<String, String>>[{}];
    for (final entry in variantsMap.entries) {
      final choices = selections[entry.key] == 'ALL'
          ? entry.value
          : [selections[entry.key]!];
      result = [
        for (final existing in result)
          for (final choice in choices) {...existing, entry.key: choice},
      ];
    }
    return result;
  }

  /// React uses the count of the last ALL dimension as its column count.
  int get gridColumns {
    for (final entry in variantsMap.entries.toList().reversed) {
      if (selections[entry.key] == 'ALL') return entry.value.length;
    }
    return 1;
  }

  Widget renderVariant(Map<String, String> variant) {
    final isSwitch = widget.activity == 'ActivitySwitch';
    final isCheckbox = widget.activity == 'ActivityCheckbox';
    final size = variant['size']!;
    final tone = variant['tone'] == 'brand'
        ? SeedControlTone.brand
        : SeedControlTone.neutral;
    final weight = variant['weight'] == 'bold'
        ? SeedLabelWeight.bold
        : SeedLabelWeight.regular;
    final disabled = variant['disabled'] == 'true';
    final checked = variant['checked'] == 'true';
    if (isSwitch) {
      return SeedSwitch(
        label: _switchLabel,
        size: switch (size) {
          '16' => SeedSwitchSize.size16,
          '24' => SeedSwitchSize.size24,
          _ => SeedSwitchSize.size32,
        },
        tone: tone,
        defaultChecked: checked,
        enabled: !disabled,
      );
    }
    if (isCheckbox) {
      return SeedCheckbox(
        label: _checkboxLabel,
        size: size == 'large'
            ? SeedCheckboxSize.large
            : SeedCheckboxSize.medium,
        weight: weight,
        tone: tone,
        defaultChecked: checked,
        enabled: !disabled,
      );
    }
    return SeedRadioGroup<String>(
      defaultValue: 'a',
      enabled: !disabled,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (var i = 0; i < 3; i++) ...[
            if (i > 0) const SizedBox(height: SeedDimension.x1),
            SeedRadio<String>(
              value: ['a', 'b', 'c'][i],
              label: _radioLabels[i],
              size: size == 'large'
                  ? SeedRadioSize.large
                  : SeedRadioSize.medium,
              weight: weight,
              tone: tone,
              enabled: !disabled,
            ),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final showGrid = ShowcaseGrid.of(context);
    final variants = combinations;
    final columns = gridColumns;
    // React uses repeat(N, 1fr) inside a 16px inset with N-1 16px gaps.
    // The parent may be narrower than MediaQuery in an embedded host.
    return LayoutBuilder(
      builder: (context, viewport) {
        final cellWidth = max(
          0.0,
          (viewport.maxWidth - 32 - (columns - 1) * 16) / columns,
        );
        return Column(
          children: [
            Expanded(
              child: Stack(
                children: [
                  if (showGrid.value)
                    const Positioned.fill(
                      child: CustomPaint(painter: ShowcaseGridPainter()),
                    ),
                  LayoutBuilder(
                    builder: (context, preview) => SingleChildScrollView(
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: ConstrainedBox(
                            constraints: BoxConstraints(
                              minHeight: max(0.0, preview.maxHeight - 32),
                            ),
                            child: SizedBox(
                              width: cellWidth * columns + 16 * (columns - 1),
                              child: ShowcaseRows(
                                columns: columns,
                                children: [
                                  for (final variant in variants)
                                    Align(
                                      key: ValueKey(jsonEncode(variant)),
                                      alignment: AlignmentDirectional.topStart,
                                      child: renderVariant(variant),
                                    ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            // Only short viewports constrain the panel; a 6-row Checkbox
            // panel remains its natural 6×52px + 1px border height.
            ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: max(0, viewport.maxHeight - 40),
              ),
              child: Container(
                decoration: BoxDecoration(
                  border: Border(
                    top: BorderSide(color: Theme.of(context).dividerColor),
                  ),
                ),
                padding: const EdgeInsets.only(top: 1),
                child: SafeArea(
                  top: false,
                  child: SingleChildScrollView(
                    child: Column(
                      children: [
                        _controlRow(
                          _gridLabel,
                          SeedSwitch(
                            size: SeedSwitchSize.size24,
                            checked: showGrid.value,
                            onCheckedChange: (checked) =>
                                showGrid.value = checked,
                            semanticsLabel: _gridLabel,
                          ),
                        ),
                        for (final entry in variantsMap.entries)
                          _controlRow(
                            entry.key,
                            _variantDropdown(entry.key, entry.value),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _variantDropdown(String name, List<String> variants) {
    final options = {for (final value in variants) value: value, 'ALL': 'All'};
    return DropdownButton<String>(
      key: ValueKey(name),
      value: selections[name],
      isExpanded: true,
      isDense: true,
      alignment: AlignmentDirectional.centerEnd,
      underline: const SizedBox.shrink(),
      selectedItemBuilder: (context) => [
        for (final label in options.values)
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
          ),
      ],
      items: [
        for (final entry in options.entries)
          DropdownMenuItem<String>(
            value: entry.key,
            child: Text(
              entry.value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
      ],
      onChanged: (value) {
        if (value != null) setState(() => selections[name] = value);
      },
    );
  }

  Widget _controlRow(String title, Widget control) {
    final label = Text(title, style: context.seedTypography.t5Bold);
    return Container(
      constraints: const BoxConstraints(minHeight: 52),
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(color: context.seedColor.stroke.neutralMuted),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: control is SeedSwitch && control.semanticsLabel == title
                ? ExcludeSemantics(child: label)
                : label,
          ),
          if (control is DropdownButton<String>)
            Expanded(child: control)
          else
            control,
        ],
      ),
    );
  }
}

class _QuantityPage extends StatefulWidget {
  const _QuantityPage();
  @override
  State<_QuantityPage> createState() => _QuantityPageState();
}

class _QuantityPageState extends State<_QuantityPage> {
  final quantityFormKey = GlobalKey<FormState>();
  int controlled = 2;
  int removable = 1;
  int fieldValue = 10;
  int formValue = 2;
  int? submitted;
  bool removed = false;
  bool loading = false;

  Widget qty({
    String? label,
    int? value,
    int defaultValue = 2,
    int min = 1,
    int max = 99,
    int step = 1,
    ValueChanged<int>? onChanged,
    bool removable = false,
    VoidCallback? onRemove,
    bool loading = false,
    bool incrementLoading = false,
    bool disabled = false,
    bool readOnly = false,
    bool invalid = false,
  }) {
    final picker = SeedQuantityPicker(
      value: value,
      defaultValue: defaultValue,
      min: min,
      max: max,
      step: step,
      onValueChange: onChanged,
      removable: removable,
      onRemove: onRemove,
      loading: loading,
      incrementLoading: incrementLoading,
      enabled: !disabled,
      readOnly: readOnly,
      invalid: invalid,
      valueFormatter: (value) => '$value개',
    );
    if (label == null) return picker;
    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: label,
      enabled: disabled ? false : null,
      validationResult: invalid
          ? SemanticsValidationResult.invalid
          : SemanticsValidationResult.none,
      child: picker,
    );
  }

  @override
  Widget build(BuildContext context) => _scroll([
    _section(
      '범위 경계와 자릿수',
      '최솟값·중간값·최댓값에서 action 상태와 값 표시 너비를 확인합니다.',
      _wrap([
        qty(label: '최소 수량', min: 1, max: 999, defaultValue: 1),
        qty(label: '중간 수량', min: 1, max: 999, defaultValue: 10),
        qty(label: '최대 수량', min: 1, max: 999, defaultValue: 999),
      ]),
    ),
    _section(
      '제어 상태와 step',
      '외부 상태 동기화와 step 단위 증감 동작을 확인합니다.',
      _wrap([
        qty(
          label: '제어되는 수량',
          value: controlled,
          step: 5,
          onChanged: (value) => setState(() => controlled = value),
        ),
        Text('현재 수량: $controlled개'),
      ]),
    ),
    _section(
      'Removable',
      '최소 수량에서 Decrement 버튼이 Remove 버튼으로 전환되는지 확인합니다.',
      removed
          ? _wrap([
              const Text('상품을 삭제했습니다.'),
              SeedButton(
                label: '다시 추가',
                variant: SeedButtonVariant.neutralWeak,
                onPressed: () => setState(() {
                  removed = false;
                  removable = 1;
                }),
              ),
            ])
          : qty(
              label: '삭제 가능한 수량',
              value: removable,
              removable: true,
              onChanged: (value) => setState(() => removable = value),
              onRemove: () => setState(() => removed = true),
            ),
    ),
    _section(
      'Loading',
      '버튼으로 전체 action과 Increment action의 loading 상태를 각각 확인합니다.',
      _wrap([
        SeedButton(
          label: loading ? '로딩 해제' : '로딩 시작',
          variant: SeedButtonVariant.neutralWeak,
          onPressed: () => setState(() => loading = !loading),
        ),
        qty(label: '전체 로딩 수량', loading: loading),
        qty(label: '증가 로딩 수량', incrementLoading: loading),
      ]),
    ),
    _section(
      '상태',
      'disabled, readOnly, invalid 상태의 시각적·상호작용 차이를 확인합니다.',
      _wrap([
        qty(label: '비활성 수량', disabled: true),
        qty(label: '읽기 전용 수량', readOnly: true),
        qty(label: '오류 수량', invalid: true),
      ]),
    ),
    _section(
      'Field 통합',
      '11개를 선택하면 Field와 Quantity Picker에 오류 상태를 함께 표시합니다.',
      SeedField(
        label: '구매 수량',
        required: true,
        invalid: fieldValue == 11,
        errorMessage: fieldValue == 11 ? '11개는 구매할 수 없어요.' : null,
        helperText: fieldValue == 11 ? null : '11개를 제외한 수량을 선택할 수 있습니다.',
        child: qty(
          value: fieldValue,
          invalid: fieldValue == 11,
          onChanged: (value) => setState(() => fieldValue = value),
        ),
      ),
    ),
    _section(
      'Form',
      'Hidden input이 현재 수량을 form data로 제출하는지 확인합니다.',
      Form(
        key: quantityFormKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            FormField<int>(
              initialValue: formValue,
              onSaved: (value) => formValue = value ?? 2,
              builder: (field) => Semantics(
                identifier: 'quantity',
                label: '제출할 수량',
                child: qty(
                  value: field.value ?? formValue,
                  onChanged: (value) {
                    field.didChange(value);
                    setState(() => formValue = value);
                  },
                ),
              ),
            ),
            const SizedBox(height: 12),
            _wrap([
              SeedButton(
                label: '제출',
                variant: SeedButtonVariant.neutralSolid,
                onPressed: () {
                  final form = quantityFormKey.currentState;
                  if (form == null || !form.validate()) return;
                  form.save();
                  setState(() => submitted = formValue);
                },
              ),
              if (submitted != null) Text('제출한 수량: $submitted개'),
            ]),
          ],
        ),
      ),
    ),
  ], verticalPadding: 16);
}

class _SegmentsPage extends StatelessWidget {
  const _SegmentsPage();
  static const items = [
    SeedSegment(value: '1', label: '가격 높은 순'),
    SeedSegment(value: '2', label: '할인율 높은 순'),
    SeedSegment(value: '3', label: '인기 많은 순'),
  ];

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    padding: const EdgeInsets.all(16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Column(
          children: [
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 424),
                child: SeedSegmentedControl<String>(
                  semanticsLabel: 'Sort options',
                  segments: items,
                  defaultValue: '1',
                ),
              ),
            ),
            const SizedBox(height: 16),
            SeedButton(
              label: 'Test',
              variant: SeedButtonVariant.neutralSolid,
              onPressed: () {},
            ),
          ],
        ),
        const SizedBox(height: 32),
        Row(
          children: [
            Flexible(
              fit: FlexFit.loose,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 424),
                child: SeedSegmentedControl<String>(
                  semanticsLabel: 'Sort options',
                  segments: items,
                  defaultValue: '1',
                ),
              ),
            ),
            const SizedBox(width: 16),
            SeedButton(
              label: 'Test',
              variant: SeedButtonVariant.neutralSolid,
              onPressed: () {},
            ),
          ],
        ),
      ],
    ),
  );
}

const _fruits = [
  SeedSelectItem<String>(value: 'apple', label: '사과'),
  SeedSelectItem<String>(value: 'banana', label: '바나나'),
  SeedSelectItem<String>(value: 'cherry', label: '체리'),
];
const _fruitGroups = [SeedSelectGroup<String>(items: _fruits)];

class _SelectPage extends StatefulWidget {
  const _SelectPage();
  @override
  State<_SelectPage> createState() => _SelectPageState();
}

class _SelectPageState extends State<_SelectPage> {
  List<String> value = ['apple'];
  List<String> multiValue = ['apple', 'banana'];
  String? submitted;
  String? formFruit;
  final formKey = GlobalKey<FormState>();
  final _fruitFocus = FocusNode();

  @override
  void dispose() {
    _fruitFocus.dispose();
    super.dispose();
  }

  // React HStack lets fixed-width Select wrappers shrink as flex items at
  // phone widths. A horizontal scroller here clips the second field entirely.
  Widget _selectPairRow(Widget first, Widget second, {double gap = 12}) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Flexible(fit: FlexFit.loose, child: first),
      SizedBox(width: gap),
      Flexible(fit: FlexFit.loose, child: second),
    ],
  );

  Widget _selectExplanationRow(
    Widget Function(double width) control,
    String explanation, {
    double controlWidth = 220,
    double maxReservedWidth = double.infinity,
  }) => LayoutBuilder(
    builder: (context, constraints) {
      // Reserve room for the long explanations as the HStack shrinks.
      // The controlled example only needs space for its short value label.
      final available = max(0.0, constraints.maxWidth - 16);
      final reserved = min(available * 5 / 9, maxReservedWidth);
      final resolvedWidth = min(controlWidth, available - reserved);
      return Row(
        children: [
          control(resolvedWidth),
          const SizedBox(width: 16),
          Expanded(
            child: Text(
              explanation,
              style: context.seedTypography.t3Regular.copyWith(
                color: context.seedColor.fg.neutralMuted,
              ),
            ),
          ),
        ],
      );
    },
  );

  Widget _selectSection(String title, Widget content) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        title,
        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
      ),
      const SizedBox(height: 12),
      content,
    ],
  );

  Widget select({
    List<SeedSelectGroup<String>> groups = _fruitGroups,
    FocusNode? focusNode,
    List<String>? initial,
    List<String>? selected,
    ValueChanged<List<String>>? onValueChange,
    SeedInputButtonSize size = SeedInputButtonSize.large,
    String? semanticsLabel,
    String? label,
    String? description,
    String? errorMessage,
    bool required = false,
    bool enabled = true,
    bool readOnly = false,
    bool multiple = false,
    String placeholder = '과일 선택',
    Widget? prefix,
    double menuHeight = 480,
    double width = 200,
    String Function(List<SeedSelectItem<String>>)? format,
  }) => SizedBox(
    width: width,
    child: Builder(
      builder: (context) {
        final control = SeedSelect<String>(
          semanticsLabel: semanticsLabel,
          groups: groups,
          defaultValue: initial,
          value: selected,
          onValueChange: onValueChange,
          size: size,
          multiple: multiple,
          enabled: enabled,
          readOnly: readOnly,
          invalid: errorMessage != null,
          placeholder: placeholder,
          prefixIcon: prefix,
          maxMenuHeight: menuHeight,
          formatValue: format,
        );
        if (focusNode == null &&
            label == null &&
            description == null &&
            errorMessage == null) {
          return control;
        }
        return SeedField(
          focusNode: focusNode,
          label: label,
          required: required,
          disabled: !enabled,
          readOnly: readOnly,
          helperText: description,
          errorMessage: errorMessage,
          invalid: errorMessage != null,
          errorIcon: errorMessage == null
              ? null
              : const Icon(Icons.error_rounded),
          child: control,
        );
      },
    ),
  );

  @override
  Widget build(BuildContext context) {
    final deliveries = [
      const SeedSelectGroup<String>(
        label: '국내',
        items: [
          SeedSelectItem(
            value: 'standard',
            label: '일반 배송',
            description: '3-5일 소요',
          ),
          SeedSelectItem(
            value: 'express',
            label: '빠른 배송',
            description: '1-2일 소요',
          ),
        ],
      ),
      const SeedSelectGroup<String>(
        label: '기타',
        items: [
          SeedSelectItem(value: 'pickup', label: '직접 수령'),
          SeedSelectItem(
            value: 'unavailable',
            label: '해외 배송',
            description: '현재 불가',
            enabled: false,
          ),
        ],
      ),
    ];
    List<SeedSelectGroup<String>> tracks(String prefix) => [
      SeedSelectGroup<String>(
        items: [
          for (var i = 0; i < 30; i++)
            SeedSelectItem(value: '$prefix-$i', label: 'Track ${i + 1}'),
        ],
      ),
    ];
    final english = [
      const SeedSelectGroup<String>(
        items: [
          SeedSelectItem(value: 'apple', label: 'Apple'),
          SeedSelectItem(value: 'banana', label: 'Banana'),
          SeedSelectItem(value: 'cherry', label: 'Cherry'),
          SeedSelectItem(value: 'durian', label: 'Durian'),
          SeedSelectItem(value: 'elderberry', label: 'Elderberry'),
          SeedSelectItem(value: 'fig', label: 'Fig'),
          SeedSelectItem(value: 'grape', label: 'Grape'),
          SeedSelectItem(value: 'honeydew', label: 'Honeydew'),
          SeedSelectItem(value: 'kiwi', label: 'Kiwi'),
          SeedSelectItem(value: 'lemon', label: 'Lemon'),
        ],
      ),
    ];
    return _scroll([
      _selectSection(
        'Size',
        _selectPairRow(
          select(
            semanticsLabel: '과일 large',
            size: SeedInputButtonSize.large,
            initial: const ['apple'],
            groups: const [
              SeedSelectGroup(
                items: [
                  SeedSelectItem(
                    value: 'apple',
                    label: '사과',
                    prefixIcon: Icon(Icons.star_outline),
                  ),
                  SeedSelectItem(value: 'banana', label: '바나나'),
                  SeedSelectItem(value: 'cherry', label: '체리'),
                ],
              ),
            ],
          ),
          select(
            semanticsLabel: '과일 medium',
            size: SeedInputButtonSize.medium,
            initial: const ['apple'],
          ),
        ),
      ),
      _selectSection(
        'With Field (Label / Description / Error)',
        _selectPairRow(
          select(
            label: '과일',
            description: '가장 좋아하는 과일을 골라주세요',
            initial: const ['apple'],
            required: true,
            width: 260,
          ),
          select(
            label: '배송 방법',
            description: '배송 옵션을 선택하세요',
            errorMessage: '배송 방법을 선택해야 해요',
            placeholder: '배송 방법',
            width: 260,
            groups: const [
              SeedSelectGroup(
                items: [
                  SeedSelectItem(value: 'standard', label: '일반 배송'),
                  SeedSelectItem(value: 'express', label: '빠른 배송'),
                ],
              ),
            ],
          ),
          gap: 16,
        ),
      ),
      _selectSection(
        'With Description & Groups & Disabled',
        select(
          semanticsLabel: '배송',
          groups: deliveries,
          initial: const ['standard'],
          placeholder: '배송 방법',
          width: 260,
        ),
      ),
      _selectSection(
        'Disabled / ReadOnly',
        _selectPairRow(
          select(label: '비활성', enabled: false, initial: const ['apple']),
          select(label: '읽기 전용', readOnly: true, initial: const ['banana']),
          gap: 16,
        ),
      ),
      _selectSection(
        'Controlled + onValueChange',
        _selectExplanationRow(
          (width) => select(
            semanticsLabel: '과일 제어',
            selected: value,
            onValueChange: (next) => setState(() => value = next),
            width: width,
            groups: const [
              SeedSelectGroup(
                items: [
                  SeedSelectItem(
                    value: 'apple',
                    label: '사과',
                    prefixIcon: Icon(Icons.favorite_outline),
                  ),
                  SeedSelectItem(value: 'banana', label: '바나나'),
                  SeedSelectItem(value: 'cherry', label: '체리'),
                ],
              ),
            ],
          ),
          '값: ${value.isEmpty ? '없음' : value.join(', ')}',
          controlWidth: 200,
          maxReservedWidth: 80,
        ),
      ),
      _selectSection(
        'Prefix Icon 우선순위 (static vs 선택 item)',
        _selectExplanationRow(
          (width) => select(
            semanticsLabel: 'prefix 우선순위',
            prefix: const Icon(Icons.star_outline),
            width: width,
            groups: const [
              SeedSelectGroup(
                items: [
                  SeedSelectItem(
                    value: 'apple',
                    label: '사과',
                    prefixIcon: Icon(Icons.favorite_outline),
                  ),
                  SeedSelectItem(
                    value: 'banana',
                    label: '바나나',
                    prefixIcon: Icon(Icons.diamond_outlined),
                  ),
                  SeedSelectItem(value: 'cherry', label: '체리'),
                ],
              ),
            ],
          ),
          '미선택: star · 사과/바나나: 각 item 아이콘이 star를 이김 · 체리(무아이콘): static star로 fallback',
        ),
      ),
      _selectSection(
        'Multiple × Prefix Icon',
        _selectExplanationRow(
          (width) => select(
            semanticsLabel: '다중 아이콘',
            multiple: true,
            initial: const ['apple'],
            prefix: const Icon(Icons.star_outline),
            width: width,
            groups: const [
              SeedSelectGroup(
                items: [
                  SeedSelectItem(
                    value: 'apple',
                    label: '사과',
                    prefixIcon: Icon(Icons.favorite_outline),
                  ),
                  SeedSelectItem(
                    value: 'banana',
                    label: '바나나',
                    prefixIcon: Icon(Icons.diamond_outlined),
                  ),
                  SeedSelectItem(
                    value: 'cherry',
                    label: '체리',
                    prefixIcon: Icon(Icons.add),
                  ),
                ],
              ),
            ],
          ),
          '1개 선택: 그 item 아이콘 미러 · 2개 이상: static star로 복귀',
        ),
      ),
      _selectSection(
        'Multiple',
        _selectPairRow(
          select(
            semanticsLabel: '과일 다중',
            multiple: true,
            selected: multiValue,
            onValueChange: (next) => setState(() => multiValue = next),
          ),
          select(
            semanticsLabel: '과일 다중 포맷',
            multiple: true,
            selected: multiValue,
            onValueChange: (next) => setState(() => multiValue = next),
            format: (items) => '${items.length}개 선택됨',
          ),
          gap: 16,
        ),
      ),
      _selectSection(
        'Many Items (Scroll)',
        select(
          semanticsLabel: '트랙',
          groups: tracks('track'),
          placeholder: '트랙 선택',
          width: 220,
        ),
      ),
      _selectSection(
        'Max Height',
        _selectExplanationRow(
          (width) => select(
            semanticsLabel: '트랙 높이 제한',
            groups: tracks('capped'),
            menuHeight: 160,
            placeholder: '트랙 선택',
            width: width,
          ),
          '--seed-select-max-height로 기본 480px 대신 160px까지만 열립니다 · 화면에 남은 공간이 더 좁으면 그쪽을 따릅니다',
        ),
      ),
      _selectSection(
        'Typeahead',
        select(semanticsLabel: '타입어헤드', groups: english, width: 220),
      ),
      _selectSection(
        'Form Integration',
        SizedBox(
          width: 220,
          child: Form(
            key: formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                FormField<String>(
                  validator: (_) => formFruit == null ? '과일을 선택해주세요.' : null,
                  builder: (field) => Semantics(
                    identifier: 'fruit',
                    isRequired: true,
                    child: select(
                      semanticsLabel: '과일 폼',
                      focusNode: _fruitFocus,
                      width: 220,
                      errorMessage: field.errorText,
                      selected: formFruit == null ? const [] : [formFruit!],
                      onValueChange: (next) => setState(() {
                        formFruit = next.firstOrNull;
                        field.didChange(formFruit);
                        if (field.hasError) field.validate();
                      }),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                SeedButton(
                  label: '제출',
                  onPressed: () {
                    if (formKey.currentState!.validate()) {
                      setState(() => submitted = formFruit);
                    } else {
                      _fruitFocus.requestFocus();
                    }
                  },
                ),
                if (submitted != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    '제출됨: $submitted',
                    style: context.seedTypography.t3Regular.copyWith(
                      color: context.seedColor.fg.neutralMuted,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
      _selectSection(
        'Select in BottomSheet',
        SizedBox(
          width: double.infinity,
          child: SeedButton(
            label: 'BottomSheet 열기',
            onPressed: () {
              showSeedBottomSheet<void>(
                context: context,
                child: SeedBottomSheet(
                  title: 'Select in BottomSheet',
                  showHandle: true,
                  content: const Text('BottomSheet 내부에서 Select를 열 수 있습니다.'),
                  footer: SeedSelect<String>(
                    semanticsLabel: '과일 시트',
                    groups: _fruitGroups,
                    defaultValue: const ['apple'],
                    placeholder: '과일 선택',
                  ),
                ),
              );
            },
          ),
        ),
      ),
    ], verticalPadding: 16);
  }
}

class _TimePage extends StatefulWidget {
  const _TimePage();
  @override
  State<_TimePage> createState() => _TimePageState();
}

class _TimePageState extends State<_TimePage> {
  TimeOfDay time = const TimeOfDay(hour: 13, minute: 10);
  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    padding: const EdgeInsets.all(16),
    child: Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Focus(
            autofocus: true,
            skipTraversal: true,
            child: SeedTimePicker(
              value: time,
              minuteStep: 10,
              semanticsLabel: '약속 시간',
              onValueChange: (next) => setState(() => time = next),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            '선택한 시간: ${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}',
            style: context.seedTypography.t5Regular,
          ),
        ],
      ),
    ),
  );
}

class _WheelPage extends StatefulWidget {
  const _WheelPage({required this.goBack});
  final VoidCallback goBack;
  @override
  State<_WheelPage> createState() => _WheelPageState();
}

class _WheelPageState extends State<_WheelPage> {
  bool sheetOpened = false;
  final _date = _WheelDate();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) openSheet();
    });
  }

  Future<void> openSheet() async {
    if (sheetOpened) return;
    // Stackflow's root Activity has no predecessor: useFlow().pop() is a
    // no-op, so Done/Close/Escape/scrim must leave its sheet active.
    // A pushed Activity *does* have a predecessor and must return to it.
    final rootActivity = spaIsRootRoute(context);
    sheetOpened = true;
    await showSeedBottomSheet<void>(
      context: context,
      // The React root Activity never dismisses on a pop() request. Prevent
      // closing its route instead of allowing a visible exit/re-entry cycle.
      isDismissible: !rootActivity,
      enableDrag: !rootActivity,
      child: PopScope(
        canPop: !rootActivity,
        child: _WheelSheet(date: _date, rootActivity: rootActivity),
      ),
    );
    if (!mounted) return;
    sheetOpened = false;
    if (!rootActivity) {
      widget.goBack();
    } else {
      // The overlay route was dismissed, but React keeps the root Activity
      // open; restore the sheet with the same date selection.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) openSheet();
      });
    }
  }

  // ActivityWheelPicker renders only its sheet; the page behind the
  // backdrop is empty (the sheet reopens itself on the root Activity).
  @override
  Widget build(BuildContext context) => const SizedBox.expand();
}

/// The React activity is a sheet route; Flutter's page route opens a matching
/// SEED sheet on its first frame and pops the page when the sheet closes.
class _WheelDate {
  int year = 2026;
  int month = 8;
  int day = 20;
}

class _WheelSheet extends StatefulWidget {
  const _WheelSheet({required this.date, required this.rootActivity});
  final _WheelDate date;
  final bool rootActivity;

  @override
  State<_WheelSheet> createState() => _WheelSheetState();
}

class _WheelSheetState extends State<_WheelSheet> {
  int get year => widget.date.year;
  int get month => widget.date.month;
  int get day => widget.date.day;
  int get lastDay => DateUtils.getDaysInMonth(year, month);

  // React max-content columns measured in CDP at 390/800: year 118.73,
  // month 83.09, day 86.97px. Stable widths avoid Web font-load races.
  static const double _yearColumnWidth = 119;
  static const double _monthColumnWidth = 83;
  static const double _dayColumnWidth = 87;

  void updateYear(int value) => setState(() {
    widget.date.year = value;
    widget.date.day = min(day, lastDay);
  });
  void updateMonth(int value) => setState(() {
    widget.date.month = value;
    widget.date.day = min(day, lastDay);
  });
  void nextDay() => setState(() => widget.date.day = day % lastDay + 1);

  @override
  Widget build(BuildContext context) => SeedBottomSheet(
    title: '날짜 선택',
    showHandle: true,
    onClosePressed: widget.rootActivity ? () {} : null,
    content: Center(
      child: SizedBox(
        width: 360,
        child: Focus(
          autofocus: true,
          skipTraversal: true,
          child: SeedWheelPicker(
            semanticsLabel: '날짜 선택',
            columns: [
              SeedWheelColumn.value<int>(
                items: [for (var y = 2020; y <= 2030; y++) y],
                value: year,
                width: _yearColumnWidth,
                semanticsLabel: '연도',
                semanticsValueFormatter: (value) => '$value년',
                onValueChange: (value, details) => updateYear(value),
                itemBuilder: (context, item, selected) => Center(
                  child: Text(
                    '$item년',
                    style: context.seedTypography.t10Medium.copyWith(
                      color: selected
                          ? context.seedColor.fg.neutral
                          : context.seedColor.fg.disabled,
                    ),
                  ),
                ),
              ),
              SeedWheelColumn.value<int>(
                items: [for (var m = 1; m <= 12; m++) m],
                value: month,
                width: _monthColumnWidth,
                loop: true,
                semanticsLabel: '월',
                semanticsValueFormatter: (value) => '$value월',
                onValueChange: (value, details) => updateMonth(value),
                itemBuilder: (context, item, selected) => Center(
                  child: Text(
                    '$item월',
                    style: context.seedTypography.t10Medium.copyWith(
                      color: selected
                          ? context.seedColor.fg.neutral
                          : context.seedColor.fg.disabled,
                    ),
                  ),
                ),
              ),
              SeedWheelColumn.value<int>(
                items: [for (var d = 1; d <= lastDay; d++) d],
                value: day,
                width: _dayColumnWidth,
                loop: true,
                semanticsLabel: '일',
                semanticsValueFormatter: (value) => '$value일',
                onValueChange: (value, details) =>
                    setState(() => widget.date.day = value),
                itemBuilder: (context, item, selected) => Center(
                  child: Text(
                    '$item일',
                    style: context.seedTypography.t10Medium.copyWith(
                      color: selected
                          ? context.seedColor.fg.neutral
                          : context.seedColor.fg.disabled,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
    footer: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Semantics(
          container: true,
          liveRegion: true,
          child: Text(
            '$year년 $month월 $day일',
            style: context.seedTypography.t5Regular,
          ),
        ),
        const SizedBox(height: 12),
        SeedButton(
          label: '다음 날로 변경',
          variant: SeedButtonVariant.neutralWeak,
          size: SeedButtonSize.large,
          isFullWidth: true,
          onPressed: nextDay,
        ),
        const SizedBox(height: 12),
        SeedButton(
          label: '완료',
          variant: SeedButtonVariant.neutralSolid,
          size: SeedButtonSize.large,
          isFullWidth: true,
          onPressed: widget.rootActivity
              ? () {}
              : () => Navigator.of(context).pop(),
        ),
      ],
    ),
  );
}

class _AttachmentPage extends StatelessWidget {
  const _AttachmentPage({required this.display});
  final bool display;

  @override
  Widget build(BuildContext context) => _scroll(
    display
        ? const [
            _AttachmentDemo(
              title: 'AttachmentDisplay',
              description: 'trigger 클릭 시 외부 피커 호출 시뮬레이션 (50% 확률로 실패)',
              display: true,
            ),
            _AttachmentDemo(
              title: 'AttachmentDisplayReorderable',
              description: '드래그로 순서 변경 가능',
              display: true,
              reorderable: true,
            ),
            _AttachmentDemo(
              title: 'Customizing Items (대표사진 배지)',
              description: '첫 번째 이미지에 ItemBadge 표시',
              display: true,
              initialCount: 2,
              featured: true,
              presetPrefix: 'customizing',
            ),
            _AttachmentDemo(
              title: 'Disabled',
              description: 'trigger는 비활성, 제거는 가능',
              display: true,
              initialCount: 2,
              enabled: false,
              presetPrefix: 'disabled',
            ),
            _AttachmentDemo(
              title: 'Read Only',
              description: 'trigger·제거·순서 변경 모두 비활성',
              display: true,
              initialCount: 3,
              readOnly: true,
              presetPrefix: 'readonly',
            ),
            _AttachmentDemo(
              title: 'Field Integration',
              description: 'label·description·errorMessage 전달',
              display: true,
              invalid: true,
              showRequiredIndicator: true,
              errorMessage: '사진을 1장 이상 등록해 주세요.',
            ),
            _AttachmentDemo(
              title: 'Video Duration (재생시간 배지)',
              description: '동영상 항목에 ItemDurationBadge 표시',
              display: true,
              initialCount: 3,
              showDivider: false,
              presetPrefix: 'duration',
              // As the official video-duration example, a media picker is
              // assumed to return each video's duration with its thumbnail.
              presetDurations: {
                1: Duration(seconds: 125),
                2: Duration(seconds: 3725),
              },
            ),
          ]
        : const [
            _AttachmentDemo(
              title: 'AttachmentInput (image/*)',
              description: '업로드 상태 시뮬레이션 (50% 확률로 실패)',
              imagesOnly: true,
            ),
            _AttachmentDemo(
              title: 'AttachmentInput (all files)',
              description: '업로드 상태 시뮬레이션 (50% 확률로 실패)',
            ),
            _AttachmentDemo(
              title: 'AttachmentDropzone (image/*)',
              description: '업로드 상태 시뮬레이션 (50% 확률로 실패)',
              imagesOnly: true,
              dropzone: true,
            ),
            _AttachmentDemo(
              title: 'AttachmentDropzone (all files)',
              description: '업로드 상태 시뮬레이션 (50% 확률로 실패)',
              dropzone: true,
            ),
            _AttachmentDemo(
              title: 'AttachmentInputReorderable (image/*)',
              description: '업로드 상태 시뮬레이션 (50% 확률로 실패)',
              imagesOnly: true,
              reorderable: true,
            ),
            _AttachmentDemo(
              title: 'AttachmentInputReorderable (all files)',
              description: '업로드 상태 시뮬레이션 (50% 확률로 실패)',
              reorderable: true,
            ),
            _AttachmentDemo(
              title: 'AttachmentDropzoneReorderable (image/*)',
              description: '업로드 상태 시뮬레이션 (50% 확률로 실패)',
              imagesOnly: true,
              dropzone: true,
              reorderable: true,
            ),
            _AttachmentDemo(
              title: 'AttachmentDropzoneReorderable (all files)',
              description: '업로드 상태 시뮬레이션 (50% 확률로 실패)',
              dropzone: true,
              reorderable: true,
              showDivider: false,
            ),
          ],
    verticalPadding: 16,
  );
}

/// The public attachment widget accepts UI entries, not native File objects.
/// File input selects native files; the display demos simulate media picking.
class _AttachmentDemo extends StatefulWidget {
  const _AttachmentDemo({
    required this.title,
    required this.description,
    this.display = false,
    this.imagesOnly = false,
    this.dropzone = false,
    this.reorderable = false,
    this.enabled = true,
    this.readOnly = false,
    this.initialCount = 0,
    this.presetPrefix,
    this.featured = false,
    this.presetDurations = const {},
    this.maxCount = 5,
    this.errorMessage,
    this.invalid,
    this.showRequiredIndicator = false,
    this.labelWeight = SeedFieldLabelWeight.medium,
    this.indicator,
    this.onEntriesChanged,
    this.showDivider = true,
    this.simulateUpload = true,
  });

  final String title;
  final String description;
  final bool display;
  final bool imagesOnly;
  final bool dropzone;
  final bool reorderable;
  final bool enabled;
  final bool readOnly;
  final int initialCount;
  final String? presetPrefix;
  final bool featured;

  /// Video durations of the preset entries, keyed by their zero-based index.
  final Map<int, Duration> presetDurations;
  final int maxCount;
  final String? errorMessage;
  final bool? invalid;
  final bool showRequiredIndicator;
  final SeedFieldLabelWeight labelWeight;
  final String? indicator;
  final ValueChanged<List<SeedAttachmentItem>>? onEntriesChanged;
  final bool showDivider;
  final bool simulateUpload;

  @override
  State<_AttachmentDemo> createState() => _AttachmentDemoState();
}

class _AttachmentDemoState extends State<_AttachmentDemo> {
  // The attachment tile supplies a fallback for images above this preview limit.
  static const _maxPreviewBytes = 10 * 1024 * 1024;

  late final SeedAttachmentController controller;
  final Random random = Random();
  final Map<String, Timer> timers = {};
  int counter = 0;
  bool picking = false;
  bool draggingOver = false;

  SeedAttachmentItem newItem({bool completed = false}) {
    counter++;
    final id = completed && widget.presetPrefix != null
        ? '${widget.presetPrefix}-${counter - 1}'
        : '${widget.title.replaceAll(' ', '-')}-$counter';
    return SeedAttachmentItem(
      id: id,
      type: widget.imagesOnly || widget.display
          ? SeedAttachmentType.image
          : SeedAttachmentType.file,
      thumbnailUrl: widget.imagesOnly || widget.display
          ? 'https://picsum.photos/seed/${Uri.encodeComponent(id)}/200/200'
          : null,
      status: completed
          ? SeedAttachmentStatus.success
          : SeedAttachmentStatus.uploading,
      progress: completed ? 1 : null,
      isRepresentative: widget.featured && counter == 1,
      duration: completed ? widget.presetDurations[counter - 1] : null,
    );
  }

  @override
  void initState() {
    super.initState();
    final initial = [
      for (var i = 0; i < widget.initialCount; i++) newItem(completed: true),
    ];
    controller = SeedAttachmentController(
      items: initial,
      maxCount: widget.maxCount,
      enabled: widget.enabled,
      readOnly: widget.readOnly,
    );
    controller.addListener(changed);
  }

  void changed() {
    final items = controller.items;
    timers.removeWhere((id, timer) {
      if (items.any((item) => item.id == id)) return false;
      timer.cancel();
      return true;
    });
    if (widget.featured) {
      controller.replaceItems([
        for (var index = 0; index < items.length; index++)
          items[index].copyWith(isRepresentative: index == 0),
      ], notify: false);
    }
    widget.onEntriesChanged?.call(controller.items);
  }

  Future<void> pickFiles() async {
    if (picking || !controller.canAdd) return;
    picking = true;
    try {
      final files = await openFiles(
        acceptedTypeGroups: widget.imagesOnly
            ? const [
                XTypeGroup(
                  label: 'Images',
                  extensions: [
                    'jpg',
                    'jpeg',
                    'png',
                    'gif',
                    'webp',
                    'bmp',
                    'heic',
                    'avif',
                  ],
                  mimeTypes: ['image/*'],
                  uniformTypeIdentifiers: ['public.image'],
                  webWildCards: ['image/*'],
                ),
              ]
            : const [],
      );
      await receiveFiles(files);
    } catch (_) {
      if (mounted) {
        SeedSnackbarProvider.of(
          context,
        ).show(child: const SeedSnackbar(message: '파일을 열지 못했습니다. 다시 선택해주세요.'));
      }
    } finally {
      picking = false;
    }
  }

  static String _formatAttachmentBytes(int bytes) {
    const units = ['B', 'KB', 'MB', 'GB', 'TB'];
    var value = bytes.toDouble();
    var unit = 0;
    while (value >= 1024 && unit < units.length - 1) {
      value /= 1024;
      unit++;
    }
    final rounded = value.toStringAsFixed(1);
    return '${rounded.replaceFirst(RegExp(r'\.0$'), '')} ${units[unit]}';
  }

  Future<Uint8List> _readFilePrefix(XFile file, int end) async {
    if (end == 0) return Uint8List(0);
    final bytes = BytesBuilder(copy: false);
    await for (final chunk in file.openRead(0, end)) {
      bytes.add(chunk);
    }
    return bytes.takeBytes();
  }

  Future<void> receiveFiles(List<XFile> files) async {
    if (!mounted || !controller.canAdd) return;
    for (final file in files) {
      if (!mounted || !controller.canAdd) break;
      try {
        final size = await file.length();
        if (!mounted || !controller.canAdd) break;
        final headerLength = min(size, defaultMagicNumbersMaxLength);
        final header = await _readFilePrefix(file, headerLength);
        if (!mounted || !controller.canAdd) break;
        // Browser file.type wins, including an explicitly empty type. Native
        // file selectors may omit MIME entirely, so retain header detection.
        final mime =
            file.mimeType ?? lookupMimeType(file.name, headerBytes: header);
        final image =
            widget.imagesOnly && (mime?.startsWith('image/') ?? false);
        if (widget.imagesOnly && !image) {
          SeedSnackbarProvider.of(context).show(
            child: SeedSnackbar(message: '이미지 파일만 첨부할 수 있습니다: ${file.name}'),
          );
          continue;
        }
        ImageProvider? preview;
        if (image && size <= _maxPreviewBytes) {
          final bytes = size == headerLength
              ? header
              : await _readFilePrefix(file, size);
          preview = MemoryImage(bytes);
        }
        if (!mounted || !controller.canAdd) break;
        counter++;
        final item = SeedAttachmentItem(
          id: '${widget.title}-$counter',
          name: file.name,
          sizeText: _formatAttachmentBytes(size),
          type: image ? SeedAttachmentType.image : SeedAttachmentType.file,
          imageProvider: preview,
          status: widget.simulateUpload
              ? SeedAttachmentStatus.uploading
              : SeedAttachmentStatus.pending,
          progress: widget.simulateUpload ? 0 : null,
        );
        controller.addEntries([item]);
        if (widget.simulateUpload) upload(item.id, controller);
      } catch (_) {
        if (mounted) {
          SeedSnackbarProvider.of(context)
              .show(child: SeedSnackbar(message: '파일을 읽지 못했습니다: ${file.name}'));
        }
      }
    }
  }

  void add(SeedAttachmentController target) {
    if (!target.canAdd) return;
    final item = newItem();
    target.addEntries([item]);
    upload(item.id, target);
  }

  void upload(String id, SeedAttachmentController target) {
    if (!target.items.any((item) => item.id == id)) return;
    timers.remove(id)?.cancel();
    var step = 0;
    timers[id] = Timer.periodic(const Duration(milliseconds: 280), (timer) {
      step++;
      if (step == 5) {
        timers.remove(id);
        timer.cancel();
        target.updateStatus(
          id,
          random.nextBool()
              ? SeedAttachmentStatus.success
              : SeedAttachmentStatus.error,
          progress: 1,
        );
      } else {
        target.updateStatus(
          id,
          SeedAttachmentStatus.uploading,
          progress: step * .2,
        );
      }
    });
    if (!widget.display) {
      target.updateStatus(id, SeedAttachmentStatus.uploading, progress: 0);
    }
  }

  double _attachmentItemsHeight(
    BuildContext context,
    SeedAttachmentController target,
  ) {
    if (widget.dropzone && target.items.isEmpty) return 0;
    final typography = context.seedTypography;
    final textDirection = Directionality.of(context);
    final textScaler = MediaQuery.textScalerOf(context);

    double measure(String text, TextStyle style) {
      final painter = TextPainter(
        text: TextSpan(
          text: text,
          style: DefaultTextStyle.of(context).style.merge(style),
        ),
        textDirection: textDirection,
        textScaler: textScaler,
        locale: Localizations.maybeLocaleOf(context),
      )..layout();
      final height = painter.height;
      painter.dispose();
      return height;
    }

    final triggerHeight = widget.dropzone
        ? 0.0
        : max(
            80.0,
            24 +
                4 +
                measure(
                  '${target.items.length}/${widget.maxCount}',
                  typography.t2Regular,
                ) +
                16,
          );
    final hasFiles = target.items.any(
      (item) => item.type == SeedAttachmentType.file,
    );
    final fileHeight = hasFiles
        ? max(
            80.0,
            measure('Ag\nAg', typography.t2Medium) +
                measure('Ag', typography.t1Regular) +
                16,
          )
        : 0.0;
    return max(triggerHeight, max(fileHeight, target.items.isEmpty ? 0 : 80));
  }

  Widget _fileItems(BuildContext context, SeedAttachmentController target) {
    final items = _bleedingItems(context, target);
    if (!widget.dropzone) return items;
    final enabled =
        target.canAdd && (ModalRoute.of(context)?.isCurrent ?? true);
    return Column(
      children: [
        DropTarget(
          enable: enabled,
          onDragEntered: (_) => setState(() => draggingOver = true),
          onDragExited: (_) {
            // desktop_drop emits an exit synchronously from didUpdateWidget
            // when a hovered target is disabled. The zone is already rebuilding.
            if (!enabled) {
              draggingOver = false;
              return;
            }
            setState(() => draggingOver = false);
          },
          onDragDone: (details) {
            setState(() => draggingOver = false);
            receiveFiles(details.files);
          },
          child: SeedAttachmentDropzone(
            enabled: enabled,
            isDraggingOver: enabled && draggingOver,
            onTap: pickFiles,
          ),
        ),
        const SizedBox(height: SeedDimension.x2),
        items,
      ],
    );
  }

  Widget get _triggerIcon => widget.imagesOnly || widget.display
      ? const Icon(Icons.camera_alt)
      : Transform.rotate(angle: pi / 4, child: const Icon(Icons.attach_file));

  // Official attachment-input.css: the horizontal strip escapes the page's
  // 16px gutter, but its first/last items retain 16px content insets.
  // Keep the package's item rendering and remove/retry interactions intact.
  Widget _bleedingItems(
    BuildContext context,
    SeedAttachmentController target,
  ) => LayoutBuilder(
    builder: (context, constraints) {
      final child = SeedAttachmentInput(
        items: target.items,
        maxCount: widget.maxCount,
        enabled: widget.enabled,
        readOnly: widget.readOnly,
        representativeLabel: widget.featured ? '대표사진' : '대표',
        showTrigger: !widget.dropzone,
        triggerIcon: _triggerIcon,
        onAdd: widget.display ? () => add(target) : pickFiles,
        onRemove: (item) => target.remove(item.id),
        onRetry: widget.simulateUpload
            ? (item) => upload(item.id, target)
            : null,
        onReorder: widget.reorderable ? target.reorder : null,
        scrollPadding: widget.reorderable
            ? const EdgeInsets.symmetric(horizontal: SeedDimension.x4)
            : EdgeInsets.zero,
      );
      final pageGutter = SeedDimension.x4;
      final width = constraints.maxWidth;
      final height = _attachmentItemsHeight(context, target);
      return SizedBox(
        width: width,
        height: height,
        child: OverflowBox(
          alignment: Alignment.center,
          minWidth: width + pageGutter * 2,
          maxWidth: width + pageGutter * 2,
          minHeight: height,
          maxHeight: height,
          child: SizedBox(
            width: width + pageGutter * 2,
            child: widget.reorderable
                // The ListView itself owns the full bleed viewport and uses
                // internal scrollPadding for the CSS 16px content inset.
                ? child
                : SingleChildScrollView(
                    key: ValueKey(
                      'forms-attachment-edge-scroll-${widget.title}',
                    ),
                    scrollDirection: Axis.horizontal,
                    child: Padding(
                      padding: EdgeInsets.symmetric(horizontal: pageGutter),
                      child: child,
                    ),
                  ),
          ),
        ),
      );
    },
  );

  @override
  void dispose() {
    for (final timer in timers.values) {
      timer.cancel();
    }
    timers.clear();
    controller.removeListener(changed);
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final field = widget.display
        ? SeedAttachmentDisplayField(
            controller: controller,
            maxEntries: widget.maxCount,
            label: widget.title,
            description: widget.description,
            errorMessage: widget.errorMessage,
            invalid: widget.invalid,
            showRequiredIndicator: widget.showRequiredIndicator,
            representativeLabel: widget.featured ? '대표사진' : '대표',
            reorderable: widget.reorderable,
            enabled: widget.enabled,
            readOnly: widget.readOnly,
            itemBuilder: _bleedingItems,
            onTrigger: add,
            onRetry: (item, target) => upload(item.id, target),
          )
        : SeedAttachmentField(
            controller: controller,
            maxCount: widget.maxCount,
            label: widget.title,
            description: widget.description,
            errorMessage: widget.errorMessage,
            invalid: widget.invalid,
            showRequiredIndicator: widget.showRequiredIndicator,
            labelWeight: widget.labelWeight,
            indicator: widget.indicator,
            triggerIcon: _triggerIcon,
            reorderable: widget.reorderable,
            enabled: widget.enabled,
            readOnly: widget.readOnly,
            itemBuilder: _fileItems,
            onAdd: pickFiles,
            onRetry: widget.simulateUpload
                ? (item, target) => upload(item.id, target)
                : null,
          );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        field,
        if (widget.showDivider) ...[
          const SizedBox(height: 24),
          const SeedDivider(),
        ],
      ],
    );
  }
}

class _FormPage extends StatefulWidget {
  const _FormPage();
  @override
  State<_FormPage> createState() => _FormPageState();
}

const _categories = <(String value, String label)>[
  ('electronics', '전자기기'),
  ('fashion', '패션/의류'),
  ('food', '식품/음료'),
  ('home', '가구/인테리어'),
  ('sports', '스포츠/레저'),
  ('beauty', '뷰티/미용'),
  ('books', '도서/음반'),
  ('toys', '완구/취미'),
  ('pet', '반려동물용품'),
  ('baby', '유아동'),
  ('digital', '디지털/가전'),
  ('car', '자동차용품'),
  ('office', '문구/오피스'),
  ('health', '건강/의료'),
  ('travel', '여행/티켓'),
  ('kitchen', '주방용품'),
  ('garden', '정원/원예'),
  ('music', '악기/음향'),
  ('art', '미술/공예'),
  ('jewelry', '쥬얼리/시계'),
  ('camping', '캠핑/아웃도어'),
  ('fishing', '낚시용품'),
  ('golf', '골프'),
  ('cycling', '자전거'),
  ('game', '게임/콘솔'),
  ('collectibles', '수집품/굿즈'),
  ('handmade', '핸드메이드'),
  ('vintage', '빈티지/앤틱'),
  ('rental', '대여서비스'),
  ('etc', '기타'),
];

class _FormPageState extends State<_FormPage> {
  static const _backgroundSegments = [
    SeedSegment(value: 'default', label: 'Default'),
    SeedSegment(value: 'basement', label: 'Basement'),
  ];
  static const _shippingOptions = [
    ('express', '빠른 배송 (1-2일)', Icons.local_fire_department_outlined),
    ('standard', '일반 배송 (3-5일)', Icons.local_shipping_outlined),
    ('drone', '드론 배송 (당일)', Icons.send_outlined),
    ('pickup', '직접 수령', Icons.directions_walk_outlined),
  ];
  static const _extraLabels = {'gift-wrap': '선물 포장', 'insurance': '보험 가입'};
  static const _fruitLabels = {'apple': '사과', 'banana': '바나나', 'orange': '오렌지'};
  static const _contactLabels = {'email': '이메일', 'phone': '전화', 'sms': '문자'};
  static const _agreementLabels = {
    'terms': '이용약관 동의 (필수)',
    'privacy': '개인정보 처리방침 동의 (필수)',
    'marketing': '마케팅 수신 동의 (선택)',
  };

  final _emailFocus = FocusNode();
  final _addressFocus = FocusNode();
  String name = '';
  String email = '';
  String address = '';
  String? category;
  String shipping = 'standard';
  String contact = 'email';
  final Set<String> extras = {};
  final Set<String> fruits = {};
  final Set<String> agreements = {};
  List<SeedAttachmentItem> attachments = [];
  double like = 5;
  RangeValues budget = const RangeValues(200000, 500000);
  String background = 'default';

  @override
  void dispose() {
    _emailFocus.dispose();
    _addressFocus.dispose();
    super.dispose();
  }

  // IME Next moves to the next input even as the keyboard resizes the form.
  void _focusNextField(FocusNode target) {
    FocusTraversalPolicy.defaultTraversalRequestFocusCallback(target);
  }

  void toggle(Set<String> values, String item, bool checked) => setState(() {
    if (checked) {
      values.add(item);
    } else {
      values.remove(item);
    }
  });

  String _currency(double value) =>
      '₩${value.round().toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => ',')}';

  void submit() {
    FocusManager.instance.primaryFocus?.unfocus();
    // ActivityForm collects successful controls in DOM order. TextField's
    // required flag is aria-required only. Even an empty file input contributes
    // one File, and JSON.stringify serializes each File as {}.
    final payload = jsonEncode({
      'name': [name],
      'email': [email],
      'address': [address],
      if (category != null) 'category': [category],
      'shipping': [shipping],
      'attachments': List.filled(
        max(1, attachments.length),
        <String, Object>{},
      ),
      if (extras.isNotEmpty)
        'extra': _extraLabels.keys.where(extras.contains).toList(),
      if (fruits.isNotEmpty)
        'fruit': _fruitLabels.keys.where(fruits.contains).toList(),
      'like-level': [like.round().toString()],
      'budget-range': [
        budget.start.round().toString(),
        budget.end.round().toString(),
      ],
      'contact': [contact],
      if (agreements.isNotEmpty)
        'agreement': _agreementLabels.keys.where(agreements.contains).toList(),
    });
    SeedSnackbarProvider.of(context).show(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * .45,
        ),
        child: SingleChildScrollView(child: SeedSnackbar(message: payload)),
      ),
    );
  }

  String categoryLabel(String value) =>
      _categories
          .where((entry) => entry.$1 == value)
          .map((entry) => entry.$2)
          .firstOrNull ??
      value;

  void chooseCategory() async {
    // The React form pushes ActivityCategorySheet and receives a value/label
    // result when the sheet activity is dismissed.
    final result = await Navigator.of(context)
        .pushNamed('/category-sheet', arguments: {'defaultValue': category});
    if (!mounted || result is! Map) return;
    final picked = result['value'];
    if (picked is String && _categories.any((entry) => entry.$1 == picked)) {
      setState(() => category = picked);
    }
  }

  Widget check(
    String key,
    String label,
    Set<String> values, {
    SeedControlTone tone = SeedControlTone.neutral,
  }) => SeedCheckbox(
    label: label,
    tone: tone,
    size: SeedCheckboxSize.large,
    checked: values.contains(key),
    onCheckedChange: (checked) => toggle(values, key, checked),
  );

  Widget extraBox(
    String value,
    String title,
    String description,
    String price,
    IconData icon,
  ) => SeedSelectBox(
    title: title,
    description: description,
    prefix: Icon(icon),
    checked: extras.contains(value),
    onCheckedChange: (checked) => toggle(extras, value, checked),
    footer: Padding(
      // The horizontal box already provides 20px left and 16px right.
      padding: const EdgeInsets.only(right: SeedDimension.x1),
      child: Text(
        price,
        style: context.seedTypography.t4Medium.copyWith(
          color: context.seedColor.fg.neutralMuted,
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) =>
      SafeArea(top: false, child: LayoutBuilder(builder: _buildLayout));

  Widget _buildHeader(BuildContext context) {
    final textPainter = TextPainter(
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 1,
    );
    var labelWidth = 0.0;
    for (final segment in _backgroundSegments) {
      textPainter.text = TextSpan(
        text: segment.label,
        style: context.seedTypography.t5Bold,
      );
      textPainter.layout();
      labelWidth = max(labelWidth, textPainter.width);
    }
    textPainter.dispose();
    // Both segments share a width and include the recipe's horizontal padding.
    final segmentWidth = max(
      86.0,
      labelWidth.ceilToDouble() + SeedDimension.x6 * 2,
    );
    return Column(
      spacing: SeedDimension.x2,
      children: [
        const SeedPageBanner(
          tone: SeedPageBannerTone.warning,
          variant: SeedPageBannerVariant.solid,
          prefixIcon: Icon(Icons.error),
          description: '입력된 정보는 브라우저에 의해 자동완성될 수 있지만 다른 곳에 저장되지 않습니다. 그럼에도 실제 정보는 입력하지 마세요.',
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: SeedDimension.x4),
          child: SizedBox(
            width:
                segmentWidth * _backgroundSegments.length +
                SeedDimension.x1 * 2,
            child: SeedSegmentedControl<String>(
              semanticsLabel: '배경색 선택',
              segments: _backgroundSegments,
              value: background,
              onValueChange: (next) => setState(() => background = next),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildLayout(BuildContext context, BoxConstraints viewport) {
    final bg = context.seedColor.bg;
    final backgroundColor = background == 'basement'
        ? bg.layerBasement
        : bg.layerDefault;
    // Keep the banner in the scroll view when a keyboard, zoom or narrow
    // window would leave too little space to edit the fields.
    final scale = MediaQuery.textScalerOf(context).scale(16) / 16;
    final pinHeader =
        viewport.maxWidth >= 300 * scale &&
        viewport.maxHeight >= 240 + 160 * scale;
    final header = Padding(
      padding: const EdgeInsets.only(bottom: SeedDimension.x2),
      child: _buildHeader(context),
    );
    Widget surface(Widget child) => AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      color: backgroundColor,
      // Keep the scrolling fields in one traversal group so the pinned
      // header and submit button cannot enter the middle of the tab order.
      child: FocusTraversalGroup(child: child),
    );
    // Leave room to scroll the fields when a short window or keyboard would
    // give a pinned button most of the available height.
    final pinSubmit =
        viewport.maxHeight >=
        MediaQuery.textScalerOf(context).scale(SeedDimension.x6) + 120;
    // The SPA uses an Android theme even in desktop browsers.
    final desktop = switch (defaultTargetPlatform) {
      TargetPlatform.macOS ||
      TargetPlatform.windows ||
      TargetPlatform.linux => true,
      _ => false,
    };
    final fieldAction = desktop ? TextInputAction.done : TextInputAction.next;
    void submitField(String _) => submit();

    final submitButton = SeedButton(
      label: '제출',
      isFullWidth: true,
      size: SeedButtonSize.large,
      variant: SeedButtonVariant.neutralSolid,
      onPressed: submit,
    );
    return Column(
      children: [
        pinHeader ? surface(header) : const SizedBox.shrink(),
        Expanded(
          child: surface(
            _scroll(
              [
                SeedTextField(
                  label: '이름',
                  autofillHints: const [AutofillHints.name],
                  textInputAction: fieldAction,
                  onEditingComplete: desktop
                      ? null
                      : () => _focusNextField(_emailFocus),
                  onFieldSubmitted: desktop ? submitField : null,
                  labelWeight: SeedFieldLabelWeight.bold,
                  required: true,
                  placeholder: '김하늘',
                  variant: SeedTextInputVariant.underline,
                  description: '이름을 입력해주세요.',
                  onChanged: (value) => name = value,
                ),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: SeedTextField(
                        label: '이메일',
                        autofillHints: const [AutofillHints.email],
                        focusNode: _emailFocus,
                        textInputAction: fieldAction,
                        onEditingComplete: desktop
                            ? null
                            : () => _focusNextField(_addressFocus),
                        onFieldSubmitted: desktop ? submitField : null,
                        indicator: '필수',
                        placeholder: 'foo@bar.baz',
                        prefixIcon: const Icon(Icons.mail_outline),
                        keyboardType: TextInputType.emailAddress,
                        description: '이메일 형식으로 입력해주세요.',
                        onChanged: (value) => email = value,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: SeedTextField(
                        label: '주소',
                        autofillHints: const [AutofillHints.fullStreetAddress],
                        focusNode: _addressFocus,
                        textInputAction: TextInputAction.done,
                        onFieldSubmitted: submitField,
                        placeholder: '대한민국 …',
                        description: '상세 주소까지 입력해주세요.',
                        maxGraphemeCount: 100,
                        onChanged: (value) => address = value,
                      ),
                    ),
                  ],
                ),
                const Divider(),
                SeedFieldButton(
                  label: '카테고리 선택',
                  labelWeight: SeedFieldLabelWeight.bold,
                  showRequiredIndicator: true,
                  description: '원하는 카테고리를 선택해주세요.',
                  placeholder: '카테고리를 선택해주세요',
                  showValueChips: false,
                  values: category == null
                      ? const []
                      : [categoryLabel(category!)],
                  onPressed: chooseCategory,
                ),
                SeedField(
                  label: '배송 방법 선택',
                  labelWeight: SeedFieldLabelWeight.bold,
                  showRequiredIndicator: true,
                  helperText: '원하는 배송 방법을 선택해주세요.',
                  child: SeedSelectBoxGroup(
                    semanticsLabel: '배송 방법 선택',
                    value: shipping,
                    columns: 2,
                    onValueChange: (next) =>
                        setState(() => shipping = next as String),
                    children: [
                      for (final (value, label, icon) in _shippingOptions)
                        SeedSelectBox(
                          value: value,
                          title: label,
                          prefix: Icon(icon),
                          control: SeedSelectBoxControl.radiomark,
                          enabled: value != 'pickup',
                        ),
                    ],
                  ),
                ),
                _AttachmentDemo(
                  title: '첨부 파일',
                  labelWeight: SeedFieldLabelWeight.bold,
                  indicator: '선택',
                  description: '사진, 영수증 등을 첨부해주세요. (최대 3장)',
                  imagesOnly: true,
                  maxCount: 3,
                  showDivider: false,
                  simulateUpload: false,
                  onEntriesChanged: (next) => attachments = next,
                ),
                const Divider(),
                SeedField(
                  label: '추가 서비스',
                  labelWeight: SeedFieldLabelWeight.bold,
                  indicatorText: '선택',
                  helperText: '원하는 추가 서비스를 선택해주세요.',
                  child: Column(
                    spacing: SeedDimension.x3,
                    children: [
                      extraBox(
                        'gift-wrap',
                        _extraLabels['gift-wrap']!,
                        '고급 포장지로 선물 포장해 드립니다.',
                        '+3,000원이 추가됩니다.',
                        Icons.card_giftcard,
                      ),
                      extraBox(
                        'insurance',
                        _extraLabels['insurance']!,
                        '배송 중 파손 시 100% 보상',
                        '+5,000원이 추가됩니다.',
                        Icons.shield_outlined,
                      ),
                    ],
                  ),
                ),
                const Divider(),
                SeedField(
                  label: '좋아하는 과일',
                  labelWeight: SeedFieldLabelWeight.bold,
                  indicatorText: '선택',
                  helperText: '좋아하는 과일을 모두 선택해주세요.',
                  // Official CheckboxGroup root: column with gapY x1.
                  child: Column(
                    spacing: SeedDimension.x1,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (final entry in _fruitLabels.entries)
                        check(entry.key, entry.value, fruits),
                    ],
                  ),
                ),
                SeedSlider(
                  values: [like],
                  min: 0,
                  max: 10,
                  ticks: const [2, 4, 6, 8],
                  markers: const [
                    SeedSliderMarker(0, '별로'),
                    SeedSliderMarker(10, '최고'),
                  ],
                  fieldLabel: '얼마나 좋아하시나요?',
                  labelWeight: SeedFieldLabelWeight.bold,
                  description: '좋아하는 정도를 0~10 사이로 선택해주세요.',
                  onValuesChange: (values) =>
                      setState(() => like = values.first),
                ),
                const Divider(),
                SeedSlider.range(
                  values: budget,
                  min: 0,
                  max: 1000000,
                  step: 50000,
                  fieldLabel: '예산 범위',
                  indicator: '선택',
                  description: '원하는 예산 범위를 선택해주세요.',
                  invalid: true,
                  errorMessage: 'Fugiat nisi exercitation incididunt qui incididunt in id laborum voluptate.',
                  valueFormatter: _currency,
                  thumbSemanticsLabelBuilder: (index) =>
                      index == 0 ? '최소' : '최대',
                  semanticsValueFormatter: (value, _) => '${value.round()}원',
                  onValuesChange: (values) => setState(
                    () => budget = RangeValues(values.first, values.last),
                  ),
                ),
                const Divider(),
                SeedRadioGroup<String>(
                  label: '선호하는 연락 방법',
                  labelWeight: SeedFieldLabelWeight.bold,
                  showRequiredIndicator: true,
                  description: '연락 받고 싶은 방법을 선택해주세요.',
                  value: contact,
                  onValueChange: (next) {
                    if (next != null) setState(() => contact = next);
                  },
                  // Official RadioGroup root: column with gapY x1.
                  child: Column(
                    spacing: SeedDimension.x1,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (final entry in _contactLabels.entries)
                        SeedRadio<String>(
                          value: entry.key,
                          label: entry.value,
                          size: SeedRadioSize.large,
                          tone: SeedControlTone.neutral,
                        ),
                    ],
                  ),
                ),
                SeedField(
                  label: '약관 동의',
                  showRequiredIndicator: true,
                  helperText: '서비스 이용을 위해 약관에 동의해주세요.',
                  child: Column(
                    spacing: SeedDimension.x1,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (final entry in _agreementLabels.entries)
                        check(entry.key, entry.value, agreements),
                    ],
                  ),
                ),
                if (!pinSubmit) submitButton,
              ],
              itemSpacing: 16,
              verticalPadding: 16,
              bottomScrollFog: true,
              header: pinHeader ? const SizedBox.shrink() : header,
            ),
          ),
        ),
        if (pinSubmit)
          SeedSnackbarAvoidOverlap(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
              child: submitButton,
            ),
          ),
      ],
    );
  }
}
