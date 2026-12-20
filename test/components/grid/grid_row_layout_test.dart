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
  Rect cell(WidgetTester tester, int index) => tester
      .getRect(find.byKey(ValueKey(index)))
      .shift(-tester.getTopLeft(find.byType(SeedGrid)));

  testWidgets('stretched rows follow child-only growth and shrinkage', (
    tester,
  ) async {
    for (final autoRows in [null, const SeedGridTrack.flex()]) {
      var height = 20.0;
      late StateSetter resize;
      await tester.pumpWidget(
        _host(
          SeedGrid(
            columns: 2,
            autoRows: autoRows,
            children: [
              StatefulBuilder(
                builder: (_, setState) {
                  resize = setState;
                  return SizedBox(key: const ValueKey(0), height: height);
                },
              ),
              const SizedBox(key: ValueKey(1), height: 48),
            ],
          ),
        ),
      );
      expect(cell(tester, 0).height, 48);
      for (final next in [80.0, 16.0]) {
        resize(() => height = next);
        await tester.pump();
        final expected = next == 80 ? 80.0 : 48.0;
        expect(tester.getSize(find.byType(SeedGrid)).height, expected);
        expect(cell(tester, 1).height, expected);
      }
    }
  });

  testWidgets('bounded stretch accepts layout-time builders', (tester) async {
    await tester.pumpWidget(
      _host(
        SeedGrid(
          children: [
            LayoutBuilder(
              builder: (_, bounds) =>
                  SizedBox(key: const ValueKey(0), height: bounds.maxWidth / 3),
            ),
          ],
        ),
      ),
    );
    expect(cell(tester, 0).size, const Size(360, 120));
  });

  testWidgets('flex sizing stays finite across weight scales', (tester) async {
    for (final weight in [double.maxFinite, double.minPositive]) {
      final track = SeedGridTrack.flex(weight);
      await tester.pumpWidget(
        _host(
          SeedGrid(
            columnTracks: [track, track],
            autoRows: track,
            children: [
              for (var i = 0; i < 4; i++)
                SizedBox(key: ValueKey(i), height: 20),
            ],
          ),
        ),
      );
      expect(cell(tester, 3), const Rect.fromLTWH(180, 20, 180, 20));
      final grid = tester.renderObject<RenderBox>(find.byType(SeedGrid));
      expect(
        grid.getDryLayout(BoxConstraints.tight(const Size(360, 120))),
        const Size(360, 120),
      );
    }
  });

  testWidgets('nested grid contributes fixed tracks to unbounded width', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(
        const Row(
          children: [
            SeedGrid(
              children: [
                SeedGrid(
                  key: marker,
                  columnTracks: [SeedGridTrack.fixed(80)],
                  children: [SizedBox(height: 20)],
                ),
              ],
            ),
          ],
        ),
      ),
    );
    expect(tester.getSize(find.byKey(marker)), const Size(80, 20));
    expect(tester.getSize(find.byType(SeedGrid).first), const Size(80, 20));
  });

  testWidgets('rejects nonfinite or negative spacing', (tester) async {
    await tester.pumpWidget(_host(const SeedGrid()));
    final context = tester.element(find.byType(SeedGrid));
    for (final value in [-1.0, double.infinity, double.nan]) {
      expect(
        () => SeedGrid(gap: value).createRenderObject(context),
        throwsA(_argumentNamed('gap')),
      );
      expect(
        () => SeedGrid(rowGap: value).createRenderObject(context),
        throwsA(_argumentNamed('rowGap')),
      );
      expect(
        () => SeedGrid(columnGap: value).createRenderObject(context),
        throwsA(_argumentNamed('columnGap')),
      );
    }
  });

  testWidgets('column flow without rows creates implicit columns', (
    tester,
  ) async {
    for (final columns in [null, 2]) {
      await tester.pumpWidget(
        _host(
          SeedGrid(
            columns: columns,
            autoFlow: Axis.vertical,
            children: [
              for (var i = 0; i < 3; i++)
                SizedBox(key: ValueKey(i), height: 20),
            ],
          ),
        ),
      );
      expect(cell(tester, 2), const Rect.fromLTWH(240, 0, 120, 20));
    }
  });

  testWidgets('column flow counts spanned rows and optionally fills holes', (
    tester,
  ) async {
    for (final dense in [false, true]) {
      await tester.pumpWidget(
        _host(
          SeedGrid(
            rows: 3,
            autoFlow: Axis.vertical,
            dense: dense,
            children: [
              for (var i = 0; i < 5; i++)
                SeedGridItem(
                  rowSpan: i < 2 ? 2 : 1,
                  child: SizedBox(key: ValueKey(i), height: i < 2 ? 40 : 20),
                ),
            ],
          ),
        ),
      );
      expect(cell(tester, 2).topLeft, Offset(dense ? 0 : 120, 40));
      expect(
        cell(tester, 3).topLeft,
        dense ? const Offset(120, 40) : const Offset(240, 0),
      );
      expect(cell(tester, 4).topLeft, Offset(240, dense ? 0 : 20));
    }
  });

  testWidgets('full span ends at the explicit boundary in column flow', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(
        const SeedGrid(
          rows: 2,
          autoFlow: Axis.vertical,
          children: [
            SeedGridItem(
              colSpan: SeedGridItem.full,
              child: SizedBox(key: ValueKey(0), height: 20),
            ),
            SizedBox(height: 20),
            SizedBox(height: 20),
          ],
        ),
      ),
    );
    expect(cell(tester, 0).width, 180);
  });

  testWidgets('locked rows extend beyond explicit columns', (tester) async {
    for (final fixed in [true, false]) {
      await tester.pumpWidget(
        _host(
          SeedGrid(
            columns: 2,
            children: [
              for (var i = 0; i < 3; i++)
                SeedGridItem(
                  rowStart: 1,
                  colStart: fixed ? i + 1 : null,
                  child: SizedBox(key: ValueKey(i), height: 20),
                ),
            ],
          ),
        ),
      );
      expect(cell(tester, 1), const Rect.fromLTWH(120, 0, 120, 20));
      expect(cell(tester, 2), const Rect.fromLTWH(240, 0, 120, 20));
    }
  });

  testWidgets('spans distribute only the height missing after single tracks', (
    tester,
  ) async {
    const items = [
      SeedGridItem(
        colStart: 1,
        rowStart: 1,
        rowEnd: 3,
        child: SizedBox(height: 100),
      ),
      SeedGridItem(
        colStart: 2,
        rowStart: 1,
        child: SizedBox(key: ValueKey(0), height: 80),
      ),
    ];
    for (final children in [items, items.reversed.toList()]) {
      await tester.pumpWidget(_host(SeedGrid(columns: 2, children: children)));
      final grid = tester.renderObject<RenderBox>(find.byType(SeedGrid));
      expect(grid.size.height, 100);
      expect(
        grid.getDryLayout(const BoxConstraints.tightFor(width: 360)),
        grid.size,
      );
      expect(cell(tester, 0).height, 90);
    }
  });

  testWidgets('an unbounded spanning item includes the internal gap once', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(
        const Row(
          children: [
            SeedGrid(
              columns: 2,
              gap: 8,
              children: [
                SeedGridItem(
                  colSpan: 2,
                  child: SizedBox(key: ValueKey(0), width: 100, height: 20),
                ),
              ],
            ),
          ],
        ),
      ),
    );
    expect(cell(tester, 0).width, 100);
    expect(tester.getSize(find.byType(SeedGrid)).width, 100);
  });

  testWidgets('grid alignment can be overridden per item', (tester) async {
    await tester.pumpWidget(
      _host(
        const SizedBox(
          height: 60,
          child: SeedGrid(
            columns: 2,
            alignment: Alignment.center,
            children: [
              SizedBox(key: ValueKey(0), width: 40, height: 20),
              SeedGridItem(
                alignment: AlignmentDirectional.bottomEnd,
                child: SizedBox(key: ValueKey(1), width: 40, height: 20),
              ),
            ],
          ),
        ),
      ),
    );
    expect(cell(tester, 0), const Rect.fromLTWH(70, 20, 40, 20));
    expect(cell(tester, 1), const Rect.fromLTWH(320, 40, 40, 20));
  });

  testWidgets('flex templates share space after gaps and update in place', (
    tester,
  ) async {
    for (final weight in [3.0, 1.0]) {
      await tester.pumpWidget(
        _host(
          SizedBox(
            height: 128,
            child: SeedGrid(
              columnTracks: [
                SeedGridTrack.flex(weight),
                const SeedGridTrack.flex(),
              ],
              rowTracks: [
                const SeedGridTrack.flex(),
                SeedGridTrack.flex(weight),
              ],
              gap: 8,
              autoFlow: Axis.vertical,
              children: [
                for (var i = 0; i < 4; i++)
                  SizedBox(key: ValueKey(i), height: 100),
              ],
            ),
          ),
        ),
      );
      final unit = 352 / (weight + 1);
      final height = 120 / (weight + 1);
      expect(cell(tester, 0), Rect.fromLTWH(0, 0, unit * weight, height));
      expect(
        cell(tester, 3),
        Rect.fromLTWH(360 - unit, 8 + height, unit, height * weight),
      );
    }
  });

  testWidgets('implicit columns follow fixed and flexible RTL template lines', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(
        const Directionality(
          textDirection: TextDirection.rtl,
          child: SeedGrid(
            columnTracks: [SeedGridTrack.fixed(60), SeedGridTrack.flex()],
            autoColumns: SeedGridTrack.fixed(40),
            autoRows: SeedGridTrack.fixed(30),
            gap: 10,
            children: [
              SeedGridItem(
                rowStart: 1,
                colStart: -2,
                child: SizedBox(key: ValueKey(0)),
              ),
              SeedGridItem(
                rowStart: 1,
                colStart: 3,
                child: SizedBox(key: ValueKey(1)),
              ),
              SeedGridItem(
                rowStart: 2,
                colSpan: SeedGridItem.full,
                child: SizedBox(key: ValueKey(2)),
              ),
            ],
          ),
        ),
      ),
    );
    expect(cell(tester, 0), const Rect.fromLTWH(50, 0, 240, 30));
    expect(cell(tester, 1), const Rect.fromLTWH(0, 0, 40, 30));
    expect(cell(tester, 2), const Rect.fromLTWH(50, 40, 310, 30));
  });

  testWidgets(
    'unbounded templates deduct fixed tracks and spanning gaps once',
    (tester) async {
      await tester.pumpWidget(
        _host(
          const Row(
            children: [
              SeedGrid(
                gap: 8,
                columnTracks: [
                  SeedGridTrack.fixed(40),
                  SeedGridTrack.flex(2),
                  SeedGridTrack.flex(),
                ],
                rowTracks: [SeedGridTrack.fixed(20), SeedGridTrack.flex()],
                autoRows: SeedGridTrack.flex(),
                children: [
                  SeedGridItem(
                    rowSpan: 2,
                    colSpan: 2,
                    child: SizedBox(key: ValueKey(0), width: 148, height: 68),
                  ),
                  SeedGridItem(
                    rowStart: 3,
                    colStart: 3,
                    child: SizedBox(key: ValueKey(1), width: 30, height: 10),
                  ),
                ],
              ),
            ],
          ),
        ),
      );
      expect(cell(tester, 0), const Rect.fromLTWH(0, 0, 148, 68));
      expect(cell(tester, 1), const Rect.fromLTWH(156, 76, 50, 40));
      final grid = tester.renderObject<RenderBox>(find.byType(SeedGrid));
      expect(grid.size, const Size(206, 116));
      expect(grid.getDryLayout(const BoxConstraints()), grid.size);
    },
  );

  testWidgets(
    'implicit flexible rows match the tallest content in loose height',
    (tester) async {
      await tester.pumpWidget(
        _host(
          const SeedGrid(
            columns: 2,
            autoRows: SeedGridTrack.flex(),
            gap: 8,
            children: [
              SizedBox(height: 16),
              SizedBox(height: 48),
              SizedBox(key: ValueKey(0), height: 20),
            ],
          ),
        ),
      );
      expect(cell(tester, 0), const Rect.fromLTWH(0, 56, 176, 48));
    },
  );

  testWidgets(
    'axis overrides stretch independently and clear back to inherited alignment',
    (tester) async {
      for (final override in [true, false]) {
        await tester.pumpWidget(
          _host(
            Directionality(
              textDirection: TextDirection.rtl,
              child: SeedGrid(
                columns: 2,
                autoRows: const SeedGridTrack.fixed(60),
                alignment: Alignment.center,
                justifyItems: SeedGridAlignment.end,
                children: [
                  SeedGridItem(
                    alignSelf: override ? SeedGridAlignment.stretch : null,
                    child: const SizedBox(
                      key: ValueKey(0),
                      width: 40,
                      height: 20,
                    ),
                  ),
                  SeedGridItem(
                    justifySelf: override ? SeedGridAlignment.stretch : null,
                    alignSelf: SeedGridAlignment.end,
                    child: const SizedBox(
                      key: ValueKey(1),
                      width: 40,
                      height: 20,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
        expect(
          cell(tester, 0),
          Rect.fromLTWH(180, override ? 0 : 20, 40, override ? 60 : 20),
        );
        expect(cell(tester, 1), Rect.fromLTWH(0, 40, override ? 180 : 40, 20));
      }
    },
  );

  testWidgets('spans crossing flexible rows use final content row heights', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(
        const SeedGrid(
          columns: 2,
          rows: 2,
          autoRows: SeedGridTrack.flex(),
          children: [
            SeedGridItem(
              column: 0,
              row: 0,
              rowSpan: 2,
              child: SizedBox(height: 100),
            ),
            SeedGridItem(
              column: 1,
              row: 1,
              rowSpan: 2,
              child: SizedBox(key: ValueKey(0), height: 90),
            ),
          ],
        ),
      ),
    );
    expect(cell(tester, 0), const Rect.fromLTWH(180, 50, 180, 90));
    expect(tester.getSize(find.byType(SeedGrid)).height, 140);
  });

  testWidgets(
    'grid axes override alignment and item alignment can replace both',
    (tester) async {
      await tester.pumpWidget(
        _host(
          const SeedGrid(
            columns: 2,
            autoRows: SeedGridTrack.fixed(60),
            alignment: Alignment.bottomRight,
            align: SeedGridAlignment.center,
            justifyItems: SeedGridAlignment.stretch,
            children: [
              SizedBox(key: ValueKey(0), width: 40, height: 20),
              SeedGridItem(
                alignment: Alignment.topLeft,
                child: SizedBox(key: ValueKey(1), width: 40, height: 20),
              ),
            ],
          ),
        ),
      );
      expect(cell(tester, 0), const Rect.fromLTWH(0, 20, 180, 20));
      expect(cell(tester, 1), const Rect.fromLTWH(180, 0, 40, 20));
    },
  );

  testWidgets('rejects conflicting or empty track templates', (tester) async {
    await tester.pumpWidget(_host(const SeedGrid()));
    final context = tester.element(find.byType(SeedGrid));
    const conflict = SeedGrid(columns: 1, columnTracks: [SeedGridTrack.flex()]);
    const empty = SeedGrid(rowTracks: []);
    expect(
      () => conflict.createRenderObject(context),
      throwsA(_argumentNamed('columnTracks')),
    );
    expect(
      () => empty.createRenderObject(context),
      throwsA(_argumentNamed('rowTracks')),
    );
  });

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
