import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seed_design/seed_design.dart';

import '../../support/seed_test_host.dart';

const _fabLabel = 'Create item';

Widget _list(ScrollController controller, String id) => ListView(
  key: PageStorageKey(id),
  controller: controller,
  children: const [SizedBox(height: 2000)],
);

Widget _host({Widget? fab, required List<Widget> lists}) => MaterialApp(
  theme: SeedThemeData.light().toThemeData(),
  home: Scaffold(
    body: Column(
      children: [
        ?fab,
        for (final list in lists) Expanded(child: list),
      ],
    ),
  ),
);

Widget _fab(ScrollController controller, {bool? extended}) =>
    SeedFloatingActionButton.extended(
      icon: const Icon(Icons.add),
      label: _fabLabel,
      onPressed: () {},
      extended: extended,
      scrollController: controller,
    );

void _expectExpanded(WidgetTester tester, bool expanded) {
  final fab = find.byType(SeedFloatingActionButton);
  final label = find.text(_fabLabel);
  expect(tester.getSize(fab).height, 48);
  expect(tester.getSize(fab).width, expanded ? greaterThan(48) : 48);
  expect(
    tester
        .widget<Opacity>(
          find.ancestor(of: label, matching: find.byType(Opacity)).first,
        )
        .opacity,
    expanded ? 1 : 0,
  );
}

void main() {
  testWidgets('first scroll uses the attached list initial offset', (
    tester,
  ) async {
    final controller = ScrollController(initialScrollOffset: 120);
    addTearDown(controller.dispose);
    // Build the FAB before the scrollable attaches to the controller.
    await tester.pumpWidget(
      _host(fab: _fab(controller), lists: [_list(controller, 'first')]),
    );
    expect(controller.offset, 120);
    _expectExpanded(tester, true);

    for (final (pixels, expanded) in [
      (100.0, true),
      (140.0, false),
      (120.0, true),
    ]) {
      controller.jumpTo(pixels);
      await tester.pumpAndSettle();
      _expectExpanded(tester, expanded);
    }
  });

  testWidgets('first scroll uses the PageStorage-restored offset', (
    tester,
  ) async {
    final controller = ScrollController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(_host(lists: [_list(controller, 'restored')]));
    controller.jumpTo(120);
    await tester.pumpAndSettle();
    await tester.pumpWidget(_host(lists: []));

    await tester.pumpWidget(
      _host(fab: _fab(controller), lists: [_list(controller, 'restored')]),
    );
    expect(controller.offset, 120);
    controller.jumpTo(100);
    await tester.pumpAndSettle();
    _expectExpanded(tester, true);
  });

  testWidgets('replacement uses its current offset and drops old events', (
    tester,
  ) async {
    final previous = ScrollController();
    final replacement = ScrollController();
    addTearDown(previous.dispose);
    addTearDown(replacement.dispose);
    Widget view(ScrollController source) => _host(
      fab: _fab(source),
      lists: [_list(previous, 'previous'), _list(replacement, 'replacement')],
    );

    await tester.pumpWidget(view(previous));
    previous.jumpTo(80);
    replacement.jumpTo(120);
    await tester.pumpAndSettle();
    _expectExpanded(tester, false);

    await tester.pumpWidget(view(replacement));
    previous.jumpTo(100);
    await tester.pumpAndSettle();
    _expectExpanded(tester, true);
    replacement.jumpTo(100);
    await tester.pumpAndSettle();
    _expectExpanded(tester, true);

    replacement.jumpTo(140);
    await tester.pumpAndSettle();
    _expectExpanded(tester, false);
  });

  testWidgets('shared positions preserve expanded and compact states', (
    tester,
  ) async {
    final controller = ScrollController();
    addTearDown(controller.dispose);
    Widget view({required bool shared}) => _host(
      fab: _fab(controller),
      lists: [
        _list(controller, 'first'),
        if (shared) _list(controller, 'second'),
      ],
    );
    ScrollPosition positionOf(String id) => tester
        .state<ScrollableState>(
          find.descendant(
            of: find.byKey(PageStorageKey(id)),
            matching: find.byType(Scrollable),
          ),
        )
        .position;

    await tester.pumpWidget(view(shared: true));
    expect(controller.positions.length, 2);
    positionOf('first').jumpTo(70);
    expect(tester.takeException(), isNull);
    await tester.pumpAndSettle();
    _expectExpanded(tester, true);

    await tester.pumpWidget(view(shared: false));
    expect(controller.offset, 70);
    controller.jumpTo(100);
    await tester.pumpAndSettle();
    _expectExpanded(tester, false);

    await tester.pumpWidget(view(shared: true));
    expect(controller.positions.length, 2);
    positionOf('second').jumpTo(60);
    positionOf('first').jumpTo(80);
    expect(tester.takeException(), isNull);
    await tester.pumpAndSettle();
    _expectExpanded(tester, false);

    await tester.pumpWidget(view(shared: false));
    expect(controller.offset, 80);
    controller.jumpTo(60);
    await tester.pumpAndSettle();
    _expectExpanded(tester, true);
  });

  testWidgets('a compact FAB tracks direction while its label is disabled', (
    tester,
  ) async {
    final controller = ScrollController(initialScrollOffset: 120);
    addTearDown(controller.dispose);
    Widget view({required bool extended}) => _host(
      fab: _fab(controller, extended: extended),
      lists: [_list(controller, 'first')],
    );

    await tester.pumpWidget(view(extended: false));
    controller.jumpTo(140);
    await tester.pumpAndSettle();
    _expectExpanded(tester, false);

    await tester.pumpWidget(view(extended: true));
    await tester.pumpAndSettle();
    _expectExpanded(tester, false);
    controller.jumpTo(120);
    await tester.pumpAndSettle();
    _expectExpanded(tester, true);
  });

  group('Label collapse', () {
    testWidgets(
      'a FAB retains its label, height and icon size in both directions',
      (tester) async {
        Widget fab(bool extended) => seedAppCentered(
          SeedFloatingActionButton.extended(
            label: 'Create item',
            icon: const Icon(Icons.add),
            extended: extended,
            onPressed: () {},
          ),
        );
        final button = find.byType(SeedFloatingActionButton);
        final icon = find.byIcon(Icons.add);
        final label = find.text('Create item');
        double opacity() => tester
            .widget<Opacity>(
              find.ancestor(of: label, matching: find.byType(Opacity)).first,
            )
            .opacity;
        void expectGeometry() {
          expect(tester.getSize(button).height, 48);
          expect(tester.getSize(icon), const Size(20, 20));
          expect(IconTheme.of(tester.element(icon)).size, 20);
        }

        await tester.pumpWidget(fab(true));
        await tester.pumpAndSettle();
        final original = tester.getSize(button);
        final element = tester.element(label);
        expectGeometry();
        for (final extended in [false, true]) {
          await tester.pumpWidget(fab(extended));
          for (var frame = 1; frame < 4; frame++) {
            await tester.pump(SeedDuration.d4 ~/ 4);
            expectGeometry();
            expect(opacity(), allOf(greaterThan(0), lessThan(1)));
            expect(
              tester.getSize(button).width,
              allOf(greaterThan(48), lessThan(original.width)),
            );
            expect(
              tester.getTopLeft(icon).dx - tester.getTopLeft(button).dx,
              allOf(greaterThan(14), lessThan(18)),
            );
            expect(
              tester.getTopLeft(label).dx - tester.getTopRight(icon).dx,
              allOf(greaterThan(0), lessThan(4)),
            );
          }
          await tester.pumpAndSettle();
          expectGeometry();
          expect(tester.element(label), same(element));
          expect(opacity(), extended ? 1 : 0);
          expect(
            tester.getSize(button),
            extended ? original : const Size(48, 48),
          );
          if (!extended) {
            expect(tester.getCenter(icon), tester.getCenter(button));
          }
        }
      },
    );

    testWidgets('large text stays within the extended FAB', (tester) async {
      await tester.pumpWidget(
        seedAppCentered(
          MediaQuery(
            data: const MediaQueryData(textScaler: TextScaler.linear(3)),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 160),
              child: SeedFloatingActionButton.extended(
                icon: const Icon(Icons.add),
                label: _fabLabel,
                onPressed: () {},
              ),
            ),
          ),
        ),
      );
      final button = find.byType(SeedFloatingActionButton);
      expect(tester.getSize(button), const Size(160, 48));
      expect(tester.getSize(find.byIcon(Icons.add)), const Size(20, 20));
      expect(tester.getSemantics(button).label, _fabLabel);
      expect(tester.takeException(), isNull);
    });
  });
}
