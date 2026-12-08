import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seed_design/seed_design.dart';

Iterable<SemanticsData> _semanticsData(SemanticsNode node) sync* {
  if (node.isInvisible) return;
  yield node.getSemanticsData();
  final children = <SemanticsNode>[];
  node.visitChildren((child) {
    children.add(child);
    return true;
  });
  for (final child in children) {
    yield* _semanticsData(child);
  }
}

SemanticsNode _semanticsRoot(WidgetTester tester) =>
    tester.binding.renderViews.single.owner!.semanticsOwner!.rootSemanticsNode!;

const _menu = [
  SeedMenuGroupData(items: [SeedMenuItemData(label: 'Sheet action')]),
];

void main() {
  for (final (name, makeOpener) in <(String, Widget Function(BuildContext))>[
    (
      'BottomSheet helper',
      (context) => TextButton(
        onPressed: () => showSeedBottomSheet<void>(
          context: context,
          skipAnimation: true,
          child: const SeedBottomSheet(
            title: 'Sheet title',
            content: Text('Sheet action'),
          ),
        ),
        child: const Text('Open'),
      ),
    ),
    (
      'snap BottomSheet helper',
      (context) => TextButton(
        onPressed: () => showSeedBottomSheet<void>(
          context: context,
          skipAnimation: true,
          snapPoints: const [SeedSheetSnapPoint.fraction(.8)],
          child: const SeedBottomSheet(
            title: 'Sheet title',
            content: Text('Sheet action'),
          ),
        ),
        child: const Text('Open'),
      ),
    ),
    (
      'BottomSheet trigger',
      (_) => SeedBottomSheetTrigger(
        skipAnimation: true,
        triggerBuilder: (_, _, toggle) =>
            TextButton(onPressed: toggle, child: const Text('Open')),
        builder: (_) => const SeedBottomSheet(
          title: 'Sheet title',
          content: Text('Sheet action'),
        ),
      ),
    ),
    (
      'MenuSheet helper',
      (context) => TextButton(
        onPressed: () => showSeedMenuSheet<void>(
          context: context,
          title: 'Sheet title',
          groups: _menu,
        ),
        child: const Text('Open'),
      ),
    ),
    (
      'MenuSheet trigger',
      (_) => SeedMenuSheetTrigger(
        skipAnimation: true,
        triggerBuilder: (_, _, toggle) =>
            TextButton(onPressed: toggle, child: const Text('Open')),
        builder: (_) =>
            const SeedMenuSheet(title: 'Sheet title', groups: _menu),
      ),
    ),
  ]) {
    testWidgets('$name exposes one dialog containing the title', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: Builder(builder: makeOpener)),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();

      final root = _semanticsRoot(tester);
      final data = _semanticsData(root).toList();
      expect(
        data.where((node) => node.role == SemanticsRole.dialog),
        hasLength(1),
      );
      expect(data.where((node) => node.label == 'Open'), isEmpty);
      expect(data.where((node) => node.label == 'Sheet title'), hasLength(1));
      expect(data.where((node) => node.label == 'Sheet action'), hasLength(1));
    });
  }

  testWidgets('responsive side panel names the route and exposes one dialog', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(402, 874);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SeedSidePanelTrigger(
            skipAnimation: true,
            triggerBuilder: (_, _, toggle) =>
                TextButton(onPressed: toggle, child: const Text('Open')),
            builder: (_) => const SeedSidePanel(
              title: 'Panel title',
              semanticsLabel: 'Panel route',
              body: Text('Panel action'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    expect(find.byType(SeedBottomSheet), findsOneWidget);
    final data = _semanticsData(_semanticsRoot(tester)).toList();
    expect(
      data.where((node) => node.role == SemanticsRole.dialog),
      hasLength(1),
    );
    expect(data.where((node) => node.label == 'Panel title'), hasLength(1));
    expect(data.where((node) => node.label == 'Panel route'), hasLength(1));
  });
}
