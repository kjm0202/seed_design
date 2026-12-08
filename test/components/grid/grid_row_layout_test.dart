import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seed_design/seed_design.dart';

Widget _host(Widget child) => MaterialApp(
  theme: SeedThemeData.light().toThemeData(),
  home: Center(child: SizedBox(width: 360, child: child)),
);

bool get _assertsEnabled {
  var enabled = false;
  assert(enabled = true);
  return enabled;
}

Matcher _argumentNamed(String name) =>
    isA<ArgumentError>().having((error) => error.name, 'name', name);

void main() {
  const marker = ValueKey('row-marker');
  const cases = [
    (start: 3, end: 2, span: null, row: 1, count: 1, y: 12.0, height: 20.0),
    (start: 4, end: 2, span: null, row: 1, count: 2, y: 12.0, height: 52.0),
    (start: 2, end: 4, span: null, row: 1, count: 2, y: 12.0, height: 52.0),
    (start: 3, end: 3, span: null, row: 2, count: 1, y: 34.0, height: 30.0),
    (start: 3, end: null, span: null, row: 2, count: 1, y: 34.0, height: 30.0),
    (start: null, end: 3, span: null, row: 1, count: 1, y: 12.0, height: 20.0),
    (
      start: 4,
      end: 2,
      span: SeedGridItem.full,
      row: 0,
      count: SeedGridItem.full,
      y: 0.0,
      height: 106.0,
    ),
  ];
  for (final cell in cases) {
    testWidgets(
      'resolves row bounds ${cell.start} to ${cell.end} with span ${cell.span}',
      (tester) async {
        final item = SeedGridItem(
          column: 1,
          rowStart: cell.start,
          rowEnd: cell.end,
          rowSpan: cell.span,
          child: const SizedBox(key: marker, height: 1),
        );
        await tester.pumpWidget(
          _host(
            SeedGrid(
              rows: 4,
              columns: 2,
              rowGap: 2,
              children: [
                for (var row = 0; row < 4; row++)
                  SeedGridItem(
                    row: row,
                    column: 0,
                    child: SizedBox(height: (row + 1) * 10.0),
                  ),
                item,
              ],
            ),
          ),
        );
        expect(tester.takeException(), isNull);
        expect(item.row, cell.row);
        expect(item.rowSpan, cell.count);
        final origin = tester.getTopLeft(find.byType(SeedGrid));
        expect(
          tester.getTopLeft(find.byKey(marker)) - origin,
          Offset(180, cell.y),
        );
        expect(tester.getSize(find.byKey(marker)), Size(180, cell.height));
      },
    );
  }

  testWidgets('shares final row offsets after distributing fill height', (
    tester,
  ) async {
    const rowCount = 200;
    const gap = 0.25;
    const height = 449.75;
    await tester.pumpWidget(
      _host(
        SizedBox(
          height: height,
          child: SeedGrid(
            columns: 2,
            rowGap: gap,
            fillHeight: true,
            children: [
              for (var row = 0; row < rowCount; row++)
                SeedGridItem(
                  column: 0,
                  row: row,
                  child: SizedBox(
                    key: ValueKey(row),
                    height: row.isEven ? 0.5 : 1.5,
                  ),
                ),
              const SeedGridItem(
                column: 1,
                rowStart: rowCount - 1,
                rowEnd: rowCount + 1,
                child: SizedBox(key: marker, height: 1),
              ),
            ],
          ),
        ),
      ),
    );
    final grid = find.byType(SeedGrid);
    expect(tester.takeException(), isNull);
    expect(tester.getSize(grid), const Size(360, height));
    final origin = tester.getTopLeft(grid);
    for (var row = 0; row < rowCount; row++) {
      final child = find.byKey(ValueKey(row));
      final top = (row ~/ 2) * 4.5 + (row.isOdd ? 1.75 : 0.0);
      expect(tester.getTopLeft(child) - origin, Offset(0, top));
      expect(tester.getSize(child).height, row.isEven ? 1.5 : 2.5);
    }
    expect(
      tester.getTopLeft(find.byKey(marker)) - origin,
      const Offset(180, 445.5),
    );
    expect(tester.getSize(find.byKey(marker)).height, 4.25);
    expect(
      tester
          .renderObject<RenderBox>(grid)
          .getDryLayout(const BoxConstraints.tightFor(width: 360)),
      const Size(360, 249.75),
    );
  });

  final invalidDimensions = <(String, Widget Function())>[
    (
      'rows',
      () => SeedGrid(
        rows: 0,
        autoFlow: Axis.vertical,
        children: const [SizedBox(height: 1)],
      ),
    ),
    ('columns', () => SeedGrid(columns: 0)),
  ];
  for (final (name, create) in invalidDimensions) {
    testWidgets('rejects invalid grid $name at the widget boundary', (
      tester,
    ) async {
      if (_assertsEnabled) {
        expect(create, throwsAssertionError);
      } else {
        await tester.pumpWidget(_host(create()));
        expect(tester.takeException(), _argumentNamed(name));
      }
    });
  }
}
