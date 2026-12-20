import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seed_design/seed_design.dart';

Widget _host(SeedGrid grid) => Directionality(
  textDirection: TextDirection.ltr,
  child: Center(child: SizedBox(width: 400, child: grid)),
);

class _ClientGridParentData extends ContainerBoxParentData<RenderBox>
    implements SeedGridParentData {
  @override
  int? column = 1, row = 1;

  @override
  int columnSpan = 2, rowSpan = 2;
}

class _ClientGridChild extends SizedBox {
  const _ClientGridChild({super.key, super.height});

  @override
  RenderConstrainedBox createRenderObject(BuildContext context) =>
      super.createRenderObject(context)..parentData = _ClientGridParentData();
}

void main() {
  const marker = ValueKey('negative-end');
  const implicitRow = ValueKey('implicit-row');

  Rect placement(WidgetTester tester, Key key) => tester
      .getRect(find.byKey(key))
      .shift(-tester.getTopLeft(find.byType(SeedGrid)));

  testWidgets('negative starts follow explicit tracks on both axes', (
    tester,
  ) async {
    for (final count in [2, 4]) {
      await tester.pumpWidget(
        _host(
          SeedGrid(
            columns: count,
            rows: count,
            children: [
              for (var i = 0; i < count; i++)
                SeedGridItem(
                  column: 0,
                  row: i,
                  child: const SizedBox(height: 20),
                ),
              const SeedGridItem(
                colStart: -2,
                rowStart: -2,
                child: SizedBox(key: marker, height: 1),
              ),
            ],
          ),
        ),
      );
      final width = 400 / count;
      expect(
        placement(tester, marker),
        Rect.fromLTWH(400 - width, (count - 1) * 20.0, width, 20),
      );
    }
  });

  testWidgets('reversed columns resolve without colliding with full span', (
    tester,
  ) async {
    for (final start in [3, -3]) {
      await tester.pumpWidget(
        _host(
          SeedGrid(
            columns: 4,
            children: [
              SeedGridItem(
                colStart: start,
                colEnd: 2,
                child: const SizedBox(key: marker, height: 20),
              ),
            ],
          ),
        ),
      );
      expect(placement(tester, marker), const Rect.fromLTWH(100, 0, 100, 20));
    }
  });

  testWidgets('lays out client parent data using its public fields', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(
        const SeedGrid(
          columns: 4,
          rows: 4,
          gap: 8,
          children: [_ClientGridChild(key: marker, height: 20)],
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    expect(placement(tester, marker), const Rect.fromLTWH(102, 8, 196, 20));
    expect(
      tester
          .renderObject<RenderBox>(find.byType(SeedGrid))
          .getDryLayout(const BoxConstraints.tightFor(width: 400)),
      const Size(400, 36),
    );
  });

  testWidgets('updates and clears negative ends with client parent data', (
    tester,
  ) async {
    Future<void> pump(int? end) => tester.pumpWidget(
      _host(
        SeedGrid(
          columns: 4,
          rows: 4,
          gap: 8,
          children: [
            SeedGridItem(
              colStart: 2,
              rowStart: 2,
              colEnd: end,
              rowEnd: end,
              child: const _ClientGridChild(key: marker, height: 1),
            ),
          ],
        ),
      ),
    );

    await pump(-1);
    expect(tester.takeException(), isNull);
    expect(placement(tester, marker), const Rect.fromLTWH(102, 8, 298, 16));
    await pump(-2);
    expect(placement(tester, marker), const Rect.fromLTWH(102, 8, 196, 8));
    await pump(null);
    expect(placement(tester, marker), const Rect.fromLTWH(102, 8, 94, 1));
    expect(tester.takeException(), isNull);
  });

  testWidgets('official column span from line 2 to -1', (tester) async {
    await tester.pumpWidget(
      _host(
        const SeedGrid(
          columns: 4,
          gap: 8,
          children: [
            SeedGridItem(colStart: 1, child: SizedBox(height: 20)),
            SeedGridItem(
              colStart: 2,
              colEnd: -1,
              child: SizedBox(key: marker, height: 20),
            ),
          ],
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    expect(placement(tester, marker), const Rect.fromLTWH(102, 0, 298, 20));
  });

  testWidgets('official row span from line 2 to -1 in column flow', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(
        SeedGrid(
          rows: 4,
          gap: 8,
          autoFlow: Axis.vertical,
          children: [
            for (var row = 0; row < 4; row++)
              SeedGridItem(
                column: 0,
                row: row,
                child: const SizedBox(height: 20),
              ),
            const SeedGridItem(
              rowStart: 2,
              rowEnd: -1,
              child: SizedBox(key: marker, height: 1),
            ),
            const SeedGridItem(
              column: 0,
              row: 4,
              child: SizedBox(key: implicitRow, height: 20),
            ),
          ],
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    expect(placement(tester, marker), const Rect.fromLTWH(204, 28, 196, 76));
    expect(
      placement(tester, marker).bottom + 8,
      placement(tester, implicitRow).top,
    );
  });

  testWidgets('end-only lines resolve after the grid or item updates', (
    tester,
  ) async {
    Future<void> pump(int trackCount, int end) => tester.pumpWidget(
      _host(
        SeedGrid(
          columns: trackCount,
          rows: trackCount,
          children: [
            for (var row = 0; row < trackCount; row++)
              SeedGridItem(
                column: 0,
                row: row,
                child: const SizedBox(height: 20),
              ),
            SeedGridItem(
              colEnd: end,
              rowEnd: end,
              child: const SizedBox(key: marker, height: 1),
            ),
          ],
        ),
      ),
    );

    await pump(2, -1);
    expect(placement(tester, marker), const Rect.fromLTWH(200, 20, 200, 20));
    await pump(4, -1);
    expect(placement(tester, marker), const Rect.fromLTWH(300, 60, 100, 20));
    await pump(4, -2);
    expect(placement(tester, marker), const Rect.fromLTWH(200, 40, 100, 20));
    await pump(4, 5);
    expect(placement(tester, marker), const Rect.fromLTWH(300, 60, 100, 20));
    expect(tester.takeException(), isNull);
  });

  testWidgets('inferred columns do not move the last explicit line', (
    tester,
  ) async {
    const children = [
      SeedGridItem(row: 0, column: 0, child: SizedBox(height: 20)),
      SeedGridItem(row: 1, column: 1, child: SizedBox(height: 20)),
      SeedGridItem(
        row: 0,
        colEnd: -1,
        child: SizedBox(key: marker, height: 20),
      ),
    ];

    await tester.pumpWidget(
      _host(
        const SeedGrid(rows: 2, autoFlow: Axis.vertical, children: children),
      ),
    );
    expect(placement(tester, marker), const Rect.fromLTWH(0, 0, 200, 20));

    await tester.pumpWidget(
      _host(
        const SeedGrid(
          columns: 2,
          rows: 2,
          autoFlow: Axis.vertical,
          children: children,
        ),
      ),
    );
    expect(placement(tester, marker), const Rect.fromLTWH(200, 0, 200, 20));
    expect(tester.takeException(), isNull);
  });
}
